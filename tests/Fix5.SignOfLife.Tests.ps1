# A server that is gone does not prove that its CA is gone (C5-04): a CA can be moved with its name and key. The health check calls a CA
# retired only when no CRL of it is current, and the five removal scripts look for a sign of life of the CA itself and stop at one. They can
# also finish a CA that was moved and then lost (L9-1). The product never runs a script text: only its functions are taken out here, with a
# directory that answers from this test. Example names only.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Entries = @((Import-PowerShellDataFile (Join-Path $script:RepoRoot 'src\Knowledge\FixScripts.Directory.psd1')).Entries)
    $script:Removal = @($script:Entries | Where-Object { $_.Id -in @('RP-37', 'RP-38', 'RP-39', 'RP-40', 'RP-41') })
    $script:Function = { param([string]$Text, [string]$Name)
        $e = $null; $ast = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$e)
        $x = $ast.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq $Name }.GetNewClosure(), $true); if ($null -eq $x) { return '' }; return $x.Extent.Text }
    $script:Ca = New-TestCertificate -Subject 'CN=Example-Moved-CA' -DaysValid 700
    $parts = @(foreach ($n in 'Read-DerItem', 'ConvertFrom-DerTime', 'Get-CrlDate', 'Get-ShortNameProof', 'Get-SignOfLife') { & $script:Function ([string]$script:Removal[0].Script) $n }) -join "`n"
    # The two reads of the directory answer from here.
    $parts = [regex]::Replace($parts, "New-Object DirectoryServices\.DirectorySearcher\(\(\[ADSI\]\('LDAP://CN=CDP[^\r\n]+", '$script:FakeSearch').Replace("([ADSI]('LDAP://CN=AIA,{0}' -f `$pks)).Children", '$script:FakeAia')
    $script:LifeFile = Join-Path $TestDrive 'life.ps1'; [IO.File]::WriteAllText($script:LifeFile, $parts, (New-Object Text.UTF8Encoding $true))
    $script:Look = { param([object[]]$Crls = @(), [object[]]$Aia = @(), $ServerGoneSince = $null, [bool]$LastCrlConfirmed = $false, [string[]]$StillThere = @())
        . $script:LifeFile
        function Get-RetirementProof([string]$HostName) { [pscustomobject]@{ Proven = ($StillThere -notcontains ($HostName -split '\.')[0]); Lines = @("asked: $HostName") } }
        function Get-ShortNameProof([string]$ShortName) { Get-RetirementProof "$ShortName.corp.example.test" }
        $rows = @($Crls | ForEach-Object { [pscustomobject]@{ Properties = @{ distinguishedname = @("CN=Example-Moved-CA,CN=$($_.Box),CN=CDP,DC=x"); certificaterevocationlist = @(, $_.Bytes); deltarevocationlist = @() } } })
        $script:FakeSearch = [pscustomobject]@{ PropertiesToLoad = (New-Object System.Collections.ArrayList) } | Add-Member -MemberType ScriptMethod -Name FindAll -Value ({ $rows }.GetNewClosure()) -PassThru
        $script:FakeAia = @($Aia | ForEach-Object { [pscustomobject]@{ Properties = @{ cACertificate = @(, $_.RawData) } } })
        Get-SignOfLife 'Example-Moved-CA' 'new-ca01.corp.example.test' @(, $script:Ca.Public.RawData) }
    $script:Crl = { param([string]$Box, [double]$HoursBefore, [double]$HoursValid) [pscustomobject]@{ Box = $Box; Bytes = [byte[]](New-TestCrl -Issuer $script:Ca -HoursBefore $HoursBefore -HoursValid $HoursValid) } }
}
Describe 'The health check: retired only without a sign of life' {
    BeforeAll {
        $script:Proof = { param([string]$Current) InModuleScope MspkiHealthCheck -Parameters @{ C = $Current } { param($C)
                $p = @{}; if ((Get-Command Get-MspkiCaRetirementProof).Parameters.ContainsKey('CurrentCrl')) { $p.CurrentCrl = $C }
                Get-MspkiCaRetirementProof @p -Kind HostRetired -Subject 'Example-Moved-CA' -HostName 'old-ca01.corp.example.test' -Dns ([pscustomobject]@{ State = 'NoSuchName'; Detail = 'x' }) -Directory ([pscustomobject]@{ State = 'NoAccount'; Detail = 'x' }) } }
        $script:Review = { param([string]$CrlStatus, [string]$CrlCode, [string]$CrlName = 'Example-Moved-CA')
            InModuleScope MspkiHealthCheck -Parameters @{ S = $CrlStatus; C = $CrlCode; N = $CrlName } { param($S, $C, $N)
                $pks = 'CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
                $inv = [pscustomobject]@{ EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Moved-CA'; CommonName = 'Example-Moved-CA'; DnsHostName = 'old-ca01.corp.example.test'; Config = 'old-ca01.corp.example.test\Example-Moved-CA'; WhenChanged = 'x'; Properties = $null; DistinguishedName = "CN=Example-Moved-CA,CN=Enrollment Services,$pks" })
                    CACertificates = @([pscustomobject]@{ CAName = 'Example-Moved-CA'; Thumbprint = 'A1B2'; Lifecycle = 'Current'; InAIA = $true; InNTAuth = $true; InCertificationAuthorities = $false; Info = [pscustomobject]@{ Subject = "CN=$N, O=Example"; SubjectKeyId = 'K1'; AuthorityKeyId = 'K0'; NotAfter = '2031-12-05T00:00:00Z'; SelfIssued = $false } })
                    CdpObjects = @([pscustomobject]@{ CAName = 'Example-Moved-CA'; Name = 'Example-Moved-CA'; HostName = 'NEW-CA01'; HasBase = $true; DistinguishedName = "CN=Example-Moved-CA,CN=NEW-CA01,CN=CDP,$pks" }); Kra = @() }
                $f = @((New-MspkiFinding -Category CA -Target 'Example-Moved-CA' -Status Fail -StatusCode DNS_FAIL -Sources 'x' -Message 'x'))
                if ($S) { $f += New-MspkiFinding -Category CRL -Target $N -Endpoint 'http://pki.example.test/a.crl' -Status $S -StatusCode $C -Sources 'x' -Message 'x' -Evidence @('This update: 2026-12-20T01:00:00Z') }
                $h = @{ 'Example-Moved-CA' = [pscustomobject]@{ Dns = [pscustomobject]@{ State = 'NoSuchName'; Detail = 'x' }; Directory = [pscustomobject]@{ State = 'NoAccount'; Detail = 'x' } } }
                foreach ($o in (Test-MspkiStaleReference -Inventory $inv -Leads @() -Findings $f -HostFacts $h)) { $o } } }
    }
    It 'a current CRL takes the proof away, and the reason is said' {
        (& $script:Proof '').Proven | Should -BeTrue
        $p = & $script:Proof 'the CRL at http://pki.example.test/a.crl is current'; $p.Proven | Should -BeFalse; $p.NotProvenWhy | Should -Match 'may work on another server'
    }
    It 'finds the CRL also when the certificate of the CA has another name than its directory object' {
        @(& $script:Review 'Pass' 'OK' 'Example Moved CA 5' | Where-Object { @($_.ConfirmedCauses | Where-Object { $_ }).Count -gt 0 }).Count | Should -Be 0
        @(& $script:Review 'Warning' 'PUBLICATION_OVERDUE' 'Example Moved CA 5' | Where-Object { @($_.ConfirmedCauses | Where-Object { $_ }).Count -gt 0 }).Count | Should -BeGreaterThan 2
    }
    It 'CRL <S>/<C>: retired <Retired>' -ForEach @(
        @{ S = 'Pass'; C = 'OK'; Retired = $false }, @{ S = 'Warning'; C = 'OBJECT_EXPIRING'; Retired = $false }
        @{ S = 'Warning'; C = 'PUBLICATION_OVERDUE'; Retired = $true }, @{ S = 'Fail'; C = 'OBJECT_EXPIRED'; Retired = $true }, @{ S = ''; C = ''; Retired = $true }
    ) {
        $out = @(& $script:Review $S $C); $stamped = @($out | Where-Object { @($_.ConfirmedCauses | Where-Object { $_ }).Count -gt 0 })
        if ($Retired) { $stamped.Count | Should -BeGreaterThan 2; return }
        $stamped.Count | Should -Be 0
        $w = @($out | Where-Object { $_.Target -eq 'Example-Moved-CA' }); $w.Count | Should -Be 1; $w[0].Status | Should -Be 'Warning'
        $w[0].Message | Should -Match 'moved to another server'; $w[0].Message | Should -Match 'nothing of it should be removed yet'
    }
}
Describe 'The dates in a CRL, read by the script itself' {
    It 'gives the day it was signed and the day the next one is due' {
        . $script:LifeFile
        $d = Get-CrlDate ([byte[]](New-TestCrl -Issuer $script:Ca -HoursBefore 24 -HoursValid 240))
        [math]::Abs(($d.Signed - [datetime]::UtcNow.AddHours(-24)).TotalMinutes) | Should -BeLessThan 5; [math]::Abs(($d.Due - [datetime]::UtcNow.AddHours(216)).TotalMinutes) | Should -BeLessThan 5
        (Get-CrlDate ([byte[]](New-TestCrl -Issuer $script:Ca -NoNextUpdate))).Due | Should -Be ([datetime]::MaxValue)
        Get-CrlDate ([byte[]](0x30, 0x04, 0x30, 0x02, 0x05, 0x00)) | Should -BeNullOrEmpty
    }
    It 'reads years after 2029 as this century, and the "next CRL publish" date before the end of validity' {
        . $script:LifeFile
        $t = [Text.Encoding]::ASCII.GetBytes('350102030405Z'); (ConvertFrom-DerTime ([byte[]](@(0x17, 13) + $t)) (Read-DerItem ([byte[]](@(0x17, 13) + $t)) 0)) | Should -Be ([datetime]::new(2035, 1, 2, 3, 4, 5, [DateTimeKind]::Utc))
        $time = { param([string]$s) [byte[]](@(0x17, 13) + [Text.Encoding]::ASCII.GetBytes($s)) }; $wrap = { param([int]$tag, [byte[]]$b) [byte[]](@($tag, $b.Length) + $b) }
        $ext = & $wrap 0x30 ([byte[]](@(0x06, 9, 0x2B, 6, 1, 4, 1, 0x82, 0x37, 0x15, 4) + (& $wrap 0x04 (& $time '270105000000Z'))))
        $crl = & $wrap 0x30 (& $wrap 0x30 ([byte[]](@(& $time '270101000000Z') + @(& $time '270108000000Z') + $ext)))
        (Get-CrlDate $crl).Due | Should -Be ([datetime]::new(2027, 1, 5, 0, 0, 0, [DateTimeKind]::Utc))
    }
}
Describe 'The removal scripts stop at a sign of life' {
    It 'a CRL signed after the day the server was lost: the CA works on, whatever the user confirms' {
        $r = & $script:Look -Crls @(& $script:Crl 'NEW-CA01' 24 1) -ServerGoneSince ([datetime]::Now.AddDays(-3)) -LastCrlConfirmed $true
        $r.Stop | Should -Match 'after the day you gave'; $r.Stop | Should -Match 'works on another server'
    }
    It 'a CA certificate it signed after that day counts as well' {
        $rsa = [System.Security.Cryptography.RSA]::Create(2048); $q = New-Object System.Security.Cryptography.X509Certificates.CertificateRequest('CN=Example-Child-CA', $rsa, [System.Security.Cryptography.HashAlgorithmName]::SHA256, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
        $sub = $q.Create((New-Object System.Security.Cryptography.X509Certificates.X500DistinguishedName 'CN=Example-Moved-CA'), [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($rsa, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1), [DateTimeOffset]::Now.AddDays(-1), [DateTimeOffset]::Now.AddDays(300), [byte[]](1, 2, 3))
        (& $script:Look -Aia @($sub) -ServerGoneSince ([datetime]::Now.AddDays(-9))).Stop | Should -Match 'certificate of CN=Example-Child-CA'
        (& $script:Look -Aia @($sub) -ServerGoneSince ([datetime]::Now.AddDays(1))).Stop | Should -Be ''
    }
    It 'a current CRL under a server that is not proven gone: the CA was moved there, whatever the user confirms' {
        (& $script:Look -Crls @(& $script:Crl 'THIRD-CA01' 24 240) -LastCrlConfirmed $true -StillThere 'THIRD-CA01').Stop | Should -Match 'moved there'
    }
    It 'a CRL that is not overdue: it cannot be known yet; the user may confirm that it was the last one' {
        $c = @(& $script:Crl 'NEW-CA01' 24 240)
        (& $script:Look -Crls $c).Stop | Should -Match 'nothing shows yet that the CA stopped'; (& $script:Look -Crls $c -LastCrlConfirmed $true).Stop | Should -Be ''
    }
    It 'an overdue CRL, or none at all, is no sign of life; what was read is written out' {
        $r = & $script:Look -Crls @(& $script:Crl 'NEW-CA01' 480 240); $r.Stop | Should -Be ''; ($r.Lines -join ' ') | Should -Match 'was signed on'
        $r = & $script:Look; $r.Stop | Should -Be ''; ($r.Lines -join ' ') | Should -Match 'holds no CRL'
    }
    It 'a CRL that cannot be read stops the script' { (& $script:Look -Crls @([pscustomobject]@{ Box = 'NEW-CA01'; Bytes = [byte[]](1..200) })).Stop | Should -Match 'nothing shows whether the CA still works' }
    It '<_> looks after its proof and before its backup, says what it proves, and has both inputs' -ForEach @('RP-37', 'RP-38', 'RP-39', 'RP-40', 'RP-41') {
        $e = @($script:Removal | Where-Object Id -EQ $_)[0]; $s = [string]$e.Script
        $at = $s.IndexOf('$life = Get-SignOfLife'); $at | Should -BeGreaterThan $s.IndexOf('$proof = Get-RetirementProof'); $at | Should -BeLessThan $s.IndexOf('# 2. Backup')
        $s | Should -Match 'What it proves: that the server is gone'; $s | Should -Match 'if \(\$life\.Stop\) \{ Exit-Result 1 '
        @($e.Parameters | ForEach-Object Name) | Should -Contain 'ServerGoneSince'; @($e.Parameters | ForEach-Object Name) | Should -Contain 'LastCrlConfirmed'; $e.Safety | Should -Match 'moved to another server is alive'
        foreach ($n in 'Read-DerItem', 'ConvertFrom-DerTime', 'Get-CrlDate', 'Get-ShortNameProof', 'Get-SignOfLife') { (& $script:Function $s $n) | Should -Be (& $script:Function ([string]$script:Removal[0].Script) $n) -Because "$n is the same in all five" }
    }
    It 'RP-39 also takes the CRL container of an earlier server, only when that one is proven gone too' {
        $s = [string]@($script:Removal | Where-Object Id -EQ 'RP-39')[0].Script
        $s | Should -Match '\$old = Get-ShortNameProof \$HostName'; $s | Should -Match 'if \(-not \$old\.Proven\) \{ Exit-Result 1 '; $s | Should -Match 'the container of an earlier server'
    }
}