# FIX-12 (VERIFY-2 V2-13; owner decision D44): RP-03 (Fix-MissingAlias.ps1) left three values to fill and filled none from the finding;
# a full name typed as -Alias created <alias>.<zone>.<zone> and still said "Result: fixed". Now -Alias is filled from the finding (the
# full host name of the address), -ZoneName is optional (the script takes the longest zone on its own DNS server that the name lies in),
# a short or full name is accepted without doubling the zone, "fixed" is said only after the expected name resolves on this DNS server,
# and the D38 exit codes apply (0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway).
# The script runs here only against stub DNS commands, in a child process (the product never runs a script). example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $root = Split-Path -Parent $PSScriptRoot
    $script:Entry = @((Import-PowerShellDataFile (Join-Path $root 'src\Knowledge\FixScripts.Dns.psd1')).Entries | Where-Object { $_.Id -eq 'RP-03' })[0]
    $script:Dir = Join-Path ([IO.Path]::GetTempPath()) ('mspki-rp03-' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($script:Dir)
    [IO.File]::WriteAllText((Join-Path $script:Dir 'Fix-MissingAlias.ps1'), [string]$script:Entry.Script, (New-Object Text.UTF8Encoding($true)))
    # Stub DNS server: zones from F12_ZONES; records in records.txt (zone|name|type|data); F12_TARGET resolves; F12_NORESOLVE: the
    # record is added but nothing resolves after it.
    $stubs = @'
function Import-Module { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) }
function Start-Sleep { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) }
$global:F12Store = Join-Path $PSScriptRoot 'records.txt'
function Get-StubRecord { if (Test-Path $global:F12Store) { @(Get-Content $global:F12Store | Where-Object { $_ } | ForEach-Object { $a = $_ -split '\|'; [pscustomobject]@{ Zone = $a[0]; Name = $a[1]; RecordType = $a[2]; Data = $a[3] } }) } else { @() } }
function Get-DnsServerZone {
    param([string]$Name, [Parameter(ValueFromRemainingArguments = $true)]$Rest)
    $z = @($env:F12_ZONES -split ',' | Where-Object { $_ } | ForEach-Object { [pscustomobject]@{ ZoneName = $_; IsReverseLookupZone = $false } })
    if ($Name) { $z = @($z | Where-Object { $_.ZoneName -eq $Name }) }
    if ($z.Count -eq 0) { return $null }
    return $z
}
function Get-DnsServerResourceRecord {
    param([string]$ZoneName, [string]$Name, [Parameter(ValueFromRemainingArguments = $true)]$Rest)
    $r = @(Get-StubRecord | Where-Object { $_.Zone -eq $ZoneName -and $_.Name -eq $Name })
    if ($r.Count -eq 0) { return $null }
    return $r
}
function Add-DnsServerResourceRecordCName {
    param([string]$ZoneName, [string]$Name, [string]$HostNameAlias)
    Add-Content -Path $global:F12Store -Value ('{0}|{1}|CNAME|{2}' -f $ZoneName, $Name, $HostNameAlias)
}
function Resolve-DnsName {
    param([string]$Name, [string]$Server, [switch]$DnsOnly, [Parameter(ValueFromRemainingArguments = $true)]$Rest)
    $n = $Name.TrimEnd('.').ToLowerInvariant()
    $a = { param($h) [pscustomobject]@{ Name = $h; Type = 'A'; NameHost = $null; IPAddress = '192.0.2.10' } }
    if ($n -eq $env:F12_TARGET) { return (& $a $n) }
    if ($env:F12_NORESOLVE) { return $null }
    foreach ($r in @(Get-StubRecord)) {
        if (('{0}.{1}' -f $r.Name, $r.Zone).ToLowerInvariant() -eq $n -and $r.RecordType -eq 'CNAME') {
            return @([pscustomobject]@{ Name = $n; Type = 'CNAME'; NameHost = $r.Data; IPAddress = $null }, (& $a $r.Data))
        }
    }
    return $null
}
'@
    [IO.File]::WriteAllText((Join-Path $script:Dir 'stubs.ps1'), $stubs, (New-Object Text.UTF8Encoding($true)))
    $script:Run = {
        param([string]$ArgLine, [string]$Zones = 'corp.example.test,example.test', [string[]]$Records = @(), [switch]$NoResolve)
        $store = Join-Path $script:Dir 'records.txt'
        if (Test-Path $store) { Remove-Item $store -Force }
        if ($Records.Count) { [IO.File]::WriteAllLines($store, $Records) }
        $env:F12_ZONES = $Zones; $env:F12_TARGET = 'web01.corp.example.test'; $env:F12_NORESOLVE = $(if ($NoResolve) { '1' } else { '' })
        $cmd = ". '{0}'; & '{1}' {2}; exit `$LASTEXITCODE" -f (Join-Path $script:Dir 'stubs.ps1'), (Join-Path $script:Dir 'Fix-MissingAlias.ps1'), $ArgLine
        $out = @(& powershell.exe -NoProfile -NonInteractive -Command $cmd 2>&1 | ForEach-Object { [string]$_ })
        $code = $LASTEXITCODE
        $after = $(if (Test-Path $store) { @(Get-Content $store | Where-Object { $_ }) } else { @() })
        [pscustomobject]@{ Code = $code; Text = ($out -join "`n"); Records = $after }
    }
}

AfterAll {
    foreach ($v in 'F12_ZONES', 'F12_TARGET', 'F12_NORESOLVE') { Remove-Item -Path ('Env:' + $v) -ErrorAction SilentlyContinue }
    if ($script:Dir -and (Test-Path $script:Dir)) { Remove-Item $script:Dir -Recurse -Force }
}

Describe 'V2-13: RP-03 fills the alias from the finding' {
    It 'fills -Alias with the full host name of the address, leaves only the target to fill, and -ZoneName optional' {
        $f = New-MspkiFinding -Stage Probe -Category CDP -Target 'Example-Sub-CA2' -Endpoint 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl' -Status Fail -StatusCode DNS_FAIL -Confidence Confirmed -Message 'The name did not resolve.' -Sources @('CA:CRLPublicationURLs')
        $v = @(InModuleScope MspkiHealthCheck -Parameters @{ F = $f } {
                param($F)
                Add-MspkiConfirmedCause -Finding $F -Cause 'dns-alias-missing' -Evidence 'The DNS servers of this forest, asked directly, say that pki.corp.example.test does not exist.'
                foreach ($e in @(Get-MspkiFixScriptCatalog)) { if ([string]$e['Id'] -eq 'RP-03') { $e['State'] = 'Offerable' } }
                $F | Add-Member -NotePropertyName Diagnosis -NotePropertyValue (Get-MspkiFindingDiagnosis -Finding $F) -Force
                Get-MspkiFixScriptView -Finding $F
            })
        $v.Count | Should -Be 1
        $v[0].Command | Should -Match ([regex]::Escape("-Alias 'pki.corp.example.test'"))
        $v[0].Command | Should -Not -Match 'ZoneName'
        $v[0].LeftText | Should -Be '1 value left to fill: TargetHost.'
    }
}

Describe 'V2-13: RP-03 accepts a short or full name without doubling the zone' {
    It 'creates pki in the longest zone the full name lies in, when no zone is given' {
        $r = & $script:Run "-Alias pki.corp.example.test -TargetHost web01.corp.example.test -BackupPath '$($script:Dir)\b1'"
        $r.Code | Should -Be 0 -Because $r.Text
        $r.Text | Should -Match 'Result: fixed - pki\.corp\.example\.test is an alias of web01\.corp\.example\.test'
        $r.Records | Should -Be @('corp.example.test|pki|CNAME|web01.corp.example.test')
    }
    It 'strips the zone from a full name given with -ZoneName (no <alias>.<zone>.<zone>)' {
        $r = & $script:Run "-Alias pki.corp.example.test -ZoneName corp.example.test -TargetHost web01.corp.example.test -BackupPath '$($script:Dir)\b2'"
        $r.Code | Should -Be 0 -Because $r.Text
        $r.Records | Should -Be @('corp.example.test|pki|CNAME|web01.corp.example.test')
    }
    It 'takes a short name with -ZoneName' {
        $r = & $script:Run "-Alias pki -ZoneName corp.example.test -TargetHost web01.corp.example.test -BackupPath '$($script:Dir)\b3'"
        $r.Code | Should -Be 0 -Because $r.Text
        $r.Records | Should -Be @('corp.example.test|pki|CNAME|web01.corp.example.test')
    }
    It 'refuses a short name without a zone, and a name outside the given zone, changing nothing (exit 1)' {
        $r = & $script:Run "-Alias pki -TargetHost web01.corp.example.test -BackupPath '$($script:Dir)\b4'"
        $r.Code | Should -Be 1 -Because $r.Text
        $r.Text | Should -Match 'Result: not fixed - .*Nothing was changed'
        $r.Records.Count | Should -Be 0
        $r = & $script:Run "-Alias pki.other.example -ZoneName corp.example.test -TargetHost web01.corp.example.test -BackupPath '$($script:Dir)\b5'"
        $r.Code | Should -Be 1 -Because $r.Text
        $r.Records.Count | Should -Be 0
    }
    It 'refuses a name that lies in no zone of this DNS server (exit 1)' {
        $r = & $script:Run "-Alias pki.other.example -TargetHost web01.corp.example.test -BackupPath '$($script:Dir)\b6'"
        $r.Code | Should -Be 1 -Because $r.Text
        $r.Text | Should -Match 'no zone on this DNS server'
        $r.Records.Count | Should -Be 0
    }
}

Describe 'V2-13: RP-03 says fixed only after the expected name resolves, with the D38 exit codes' {
    It 'says nothing to do (exit 0) when the name already has a record' {
        $r = & $script:Run "-Alias pki.corp.example.test -TargetHost web01.corp.example.test -BackupPath '$($script:Dir)\b7'" -Records @('corp.example.test|pki|CNAME|web01.corp.example.test')
        $r.Code | Should -Be 0 -Because $r.Text
        $r.Text | Should -Match 'Result: nothing to do'
    }
    It 'refuses a target that does not resolve (exit 1)' {
        $r = & $script:Run "-Alias pki.corp.example.test -TargetHost gone.corp.example.test -BackupPath '$($script:Dir)\b8'"
        $r.Code | Should -Be 1 -Because $r.Text
        $r.Records.Count | Should -Be 0
    }
    It 'stops partway (exit 2) with the undo line when the record was added but the name does not resolve' {
        $r = & $script:Run "-Alias pki.corp.example.test -TargetHost web01.corp.example.test -BackupPath '$($script:Dir)\b9'" -NoResolve
        $r.Code | Should -Be 2 -Because $r.Text
        $r.Text | Should -Match 'Result: stopped partway'
        $r.Text | Should -Not -Match 'Result: fixed'
        $r.Text | Should -Match ([regex]::Escape('Undo: Remove-DnsServerResourceRecord -ZoneName corp.example.test -Name pki -RRType CName -Force'))
    }
    It 'ends every path with exit and no throw (D38)' {
        [string]$script:Entry.Script | Should -Not -Match '(?m)^\s*[^#\r\n]*\bthrow\b'
        [string]$script:Entry.Script | Should -Match 'function Exit-Result'
    }
}
