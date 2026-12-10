# FIX-15 item 4. Red on the old behaviour, then green.
# - C3-06 (owner decision D62): "CA auditing" is Pass only when the Windows audit policy for Certification Services was also read;
#   otherwise "Partly checked", naming what was not read. The product does not read that policy, so a complete audit filter is
#   "Partly checked" and the Pass of the other CA-side settings no longer carries an auditing line.
# - C3-07 (owner decision D63): DSA is classed "Weak today: not approved for new signatures (FIPS 186-5)".
# - F13-1 (CHECK-3A C3-11): the LDAP correlation folds only findings of the same check read through two spellings of one address;
#   two different checks of the same address both stay.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:diag = { param($f) InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F } }
    $script:sd = {
        param([string]$Sddl)
        $raw = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList $Sddl
        $b = New-Object byte[] ($raw.BinaryLength); $raw.GetBinaryForm($b, 0); return , $b
    }
    $script:defaultSddl = 'O:BAG:BAD:(A;;0x200;;;AU)(A;;0x3;;;S-1-5-21-1-2-3-512)(A;;0x3;;;S-1-5-21-1-2-3-519)(A;;0x3;;;BA)'
    $script:ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA'; Properties = $null }
    $script:cfg = {
        param([hashtable]$Over = @{})
        $o = [ordered]@{ CA = 'Example-Sub-CA'; HostName = 'sub-ca01.corp.example.test'; Outcome = 'Read'; Detail = ''; ActiveCa = 'Example-Sub-CA'
            AuditFilter = [int64]127; AuditFilterRead = $true; AuditFilterMissing = $false; InterfaceFlags = [int64]0x641; InterfaceFlagsRead = $true
            PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'; EditFlags = [int64]0x11014e; EditFlagsRead = $true
            DisableExtensionList = @(); DisableExtensionListRead = $true; Security = (& $script:sd $script:defaultSddl); SecurityRead = $true; ElapsedMs = 10 }
        foreach ($k in $Over.Keys) { $o[$k] = $Over[$k] }
        return [pscustomobject]$o
    }
    $script:judge = { param($c) @(InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca; C = $c } { param($CA, $C) Test-MspkiCaConfiguration -CA $CA -Configuration $C }) }
}

Describe 'D62 / C3-06: CA auditing is never Pass while the Windows audit policy was not read' {
    It 'a complete audit filter gives "Partly checked", naming the audit policy that was not read' {
        $f = @(& $script:judge (& $script:cfg))
        $p = @($f | Where-Object { $_.Message -match 'CA auditing' })
        $p.Count | Should -Be 1
        $p[0].Status | Should -Not -Be 'Pass'
        $p[0].Status | Should -Be 'Information'
        $p[0].Message | Should -Match '^Partly checked: CA auditing on Example-Sub-CA'
        $p[0].Message | Should -Match 'not read: the Windows audit policy "Audit Certification Services"'
        ($p[0].Evidence -join "`n") | Should -Match 'auditpol'
        @($p[0].Sources) | Should -Contain 'CAHost:WMI:StdRegProv'
        (& $script:diag $p[0]).Topic | Should -Be 'CA_AUDIT_PARTLY_CHECKED'
    }
    It 'the Pass of the other CA-side settings carries no auditing line' {
        $f = @(& $script:judge (& $script:cfg))
        $pass = @($f | Where-Object { $_.Status -eq 'Pass' })
        $pass.Count | Should -Be 1
        $pass[0].Message | Should -Not -Match 'auditing'
        $pass[0].Message | Should -Match 'ESC6'
    }
    It 'never changes the exit code, never makes the run incomplete, and is not counted as a check that could not be completed' {
        $f = @(& $script:judge (& $script:cfg))
        $p = @($f | Where-Object { $_.Message -match '^Partly checked: CA auditing' })[0]
        InModuleScope MspkiHealthCheck -Parameters @{ P = $p; All = $f } {
            param($P, $All)
            Test-MspkiAdminOnlyGapFinding -Finding $P | Should -BeFalse
            $x = Get-MspkiExitCodeInfo -Code 0 -Findings @($All) -Completed $true
            ($x.Note -join ' ') | Should -Not -Match 'could not be completed'
            Get-MspkiExitCode -Findings @($All) | Should -Be 0
        }
    }
    It 'an audit filter that is off or partial stays a Warning (unchanged)' {
        $f = @(& $script:judge (& $script:cfg @{ AuditFilter = [int64]0 }))
        @($f | Where-Object { $_.Status -eq 'Warning' -and $_.Message -match '^CA auditing is off' }).Count | Should -Be 1
    }
}

Describe 'D63 / C3-07: DSA is weak today' {
    It 'every DSA entry of the algorithm table is weak today, and says why' {
        $t = Import-PowerShellDataFile (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\Knowledge\CryptoAlgorithms.psd1')
        $dsa = @($t.Algorithms | Where-Object { $_.Family -eq 'DSA' })
        $dsa.Count | Should -BeGreaterThan 0
        foreach ($e in $dsa) { [bool]$e.WeakToday | Should -BeTrue -Because $e.Name; [string]$e.Standard | Should -Match 'not approved for new signatures \(FIPS 186-5\)' -Because $e.Name }
    }
    It 'a DSA signature is classed weak today' {
        InModuleScope MspkiHealthCheck {
            (Get-MspkiSignatureCrypto -Oid '2.16.840.1.101.3.4.3.2').Class | Should -Be 'WeakToday'
            (Get-MspkiSignatureCrypto -Oid '2.16.840.1.101.3.4.3.4').Class | Should -Be 'WeakToday'
        }
    }
    It 'a DSA 2048 key is classed weak today' {
        $p = Join-Path $PSScriptRoot 'fixtures\pqc\dsa2048-root.cer'
        if (-not (Test-Path $p)) { $p = @(Get-ChildItem (Join-Path $PSScriptRoot 'fixtures') -Recurse -Filter 'dsa2048-root.cer')[0].FullName }
        InModuleScope MspkiHealthCheck -Parameters @{ P = $p } {
            param($P)
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [System.IO.File]::ReadAllBytes($P))
            $k = Get-MspkiPublicKeyCrypto -Certificate $c
            $k.Class | Should -Be 'WeakToday'
            $k.Text | Should -Be 'DSA 2048'
        }
    }
    It 'the weak-today finding names DSA and the reason' {
        InModuleScope MspkiHealthCheck { $script:MspkiQrWeakTodayText } | Should -Match 'DSA, not approved for new signatures \(FIPS 186-5\)'
    }
    It 'the how-to says so in its class table' {
        $h = [IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) 'docs\HOWTO\quantum-readiness.md'))
        $h | Should -Match '\| Weak today \|[^\n]*DSA \(not approved for new signatures, FIPS 186-5\)'
        $h | Should -Not -Match '\| Quantum-vulnerable \| RSA, ECDSA, EdDSA or DSA'
    }
}

Describe 'F13-1: the LDAP correlation folds only the same check' {
    BeforeAll {
        $script:Fold = {
            param([object[]]$In)
            InModuleScope MspkiHealthCheck -Parameters @{ In = $In } {
                param($In)
                $l = New-Object System.Collections.ArrayList; foreach ($x in $In) { [void]$l.Add($x) }
                $n = Merge-MspkiLdapObjectFinding -Findings $l
                [pscustomobject]@{ Removed = $n; Left = @($l) }
            }
        }
        $script:Dn = 'CN=Example-Sub-CA,CN=SUB-CA01,CN=CDP,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
        $script:U1 = 'ldap:///{0}?certificateRevocationList?base?objectClass=cRLDistributionPoint' -f $script:Dn
        $script:U2 = 'ldap://dc01.corp.example.test/{0}?certificateRevocationList?base?objectClass=cRLDistributionPoint' -f $script:Dn
        $script:Mk = {
            param([string]$Id, [string]$Ep, [string]$Msg)
            [pscustomobject]@{ Id = $Id; Category = 'CRL'; Status = 'Pass'; StatusCode = 'OK'; Endpoint = $Ep; Target = 'Example-Sub-CA'; Message = $Msg; Evidence = @('e') }
        }
    }
    It 'two different checks of the same address both stay, and neither gets a "read through" line' {
        $a = & $script:Mk 'F1' $script:U1 ('base CRL of Example-Sub-CA at {0}: current, next update in 6 days.' -f $script:U1)
        $b = & $script:Mk 'F2' $script:U1 ('The LDAP location {0} serves the same CRL number as the CA: published correctly.' -f $script:U1)
        $r = & $script:Fold @($a, $b)
        $r.Removed | Should -Be 0
        @($r.Left).Count | Should -Be 2
        foreach ($x in $r.Left) { ($x.Evidence -join "`n") | Should -Not -Match 'The same object was also read through' }
    }
    It 'the same check read through two spellings is still folded into one, which names the other address' {
        $a = & $script:Mk 'F1' $script:U1 ('base CRL of Example-Sub-CA at {0}: current, next update in 6 days.' -f $script:U1)
        $b = & $script:Mk 'F2' $script:U2 ('base CRL of Example-Sub-CA at {0}: current, next update in 6 days.' -f $script:U2)
        $r = & $script:Fold @($a, $b)
        $r.Removed | Should -Be 1
        @($r.Left)[0].Id | Should -Be 'F1'
        (@($r.Left)[0].Evidence -join "`n") | Should -Match ([regex]::Escape('The same object was also read through: ' + $script:U2))
    }
    It 'four findings (two checks, two spellings) give two, one per check' {
        $in = @(
            (& $script:Mk 'F1' $script:U1 ('base CRL of Example-Sub-CA at {0}: current.' -f $script:U1)),
            (& $script:Mk 'F2' $script:U1 ('The LDAP location {0} serves the same CRL number as the CA: published correctly.' -f $script:U1)),
            (& $script:Mk 'F3' $script:U2 ('base CRL of Example-Sub-CA at {0}: current.' -f $script:U2)),
            (& $script:Mk 'F4' $script:U2 ('The LDAP location {0} serves the same CRL number as the CA: published correctly.' -f $script:U2)))
        $r = & $script:Fold $in
        $r.Removed | Should -Be 2
        @($r.Left | ForEach-Object { $_.Id }) | Should -Be @('F1', 'F2')
    }
}
