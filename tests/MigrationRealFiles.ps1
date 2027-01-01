# FIX-4C (CHECK-4B C4B-06): the results files of the offline-root import tests, made by the product's own functions and never by hand.
# Dot-sourced inside a BeforeAll after TestHelpers.ps1, Import-Module and MigrationFixture.ps1. example.test names only.
#
# The domain side: what a run in the forest writes. Two offline roots, published in the directory as offline roots are (Certification
# Authorities and AIA), each with an Enterprise CA under it. The product's own merge, hierarchy, entity graph, results writer and reader
# make the file, so the offline roots' certificates carry no CA name, as in every real results file (an offline root has no Enrollment
# Services object). The fixture of MigrationFixture.ps1 gave its root a CA name, a shape the product never writes, and so hid C4B-06.
#
# The root side: what the product writes when it runs on the root itself (a computer in no domain): its stores are read by the product's
# own local analysis, its certificate list and results writer.
$script:cRoot = New-TestCertificate -Subject 'CN=Example Root CA, DC=example, DC=test' -DaysValid 7300
$script:cRoot2 = New-TestCertificate -Subject 'CN=Example Second Root CA, DC=example, DC=test' -DaysValid 7300 -Ecdsa
$script:cSub = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=example, DC=test' -Signer $script:cRoot.Full -WithAki -DaysValid 3650
$script:cSub2 = New-TestCertificate -Subject 'CN=Example Second Issuing CA, DC=example, DC=test' -Signer $script:cRoot2.Full -WithAki -DaysValid 3650 -Ecdsa
$script:cOther = New-TestCertificate -Subject 'CN=Example Foreign Root, DC=example, DC=test'
$script:cSame = New-TestCertificate -Subject 'CN=Example Root CA, DC=example, DC=test'
$script:cSelf = New-TestCertificate -Subject 'CN=rootca01' -IsCA $false

# The domain-side run, written by the product and read back as the planner reads it.
$script:RealRunOf = {
    # -Refused: the hosts of both CAs turn the read of their settings down (access denied), as they do for an account without the right.
    param([object[]]$Roots = @($script:cRoot.Public, $script:cRoot2.Public), [switch]$Refused)
    $p = Join-Path $TestDrive ('run-{0}.json' -f [guid]::NewGuid().ToString('N'))
    $subs = @(
        [pscustomobject]@{ Name = 'Example Issuing CA'; Host = 'ca01.corp.example.test'; Cert = $script:cSub.Public }
        [pscustomobject]@{ Name = 'Example Second Issuing CA'; Host = 'ca02.corp.example.test'; Cert = $script:cSub2.Public })
    InModuleScope MspkiHealthCheck -Parameters @{ Roots = $Roots; Subs = $subs; P = $p; N = $script:Now; Refused = [bool]$Refused } {
        param($Roots, $Subs, $P, $N, $Refused)
        Reset-MspkiEntityGraph
        $pks = 'CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
        $cas = @(foreach ($s in $Subs) {
                [pscustomobject][ordered]@{ Name = $s.Name; CommonName = $s.Name; DisplayName = $s.Name; DnsHostName = $s.Host; Config = ($s.Host + '\' + $s.Name)
                    DistinguishedName = ('CN={0},CN=Enrollment Services,{1}' -f $s.Name, $pks); Templates = @('WebServer'); EnrollmentServers = @(); Flags = 10
                    WhenCreated = '2026-01-01T00:00:00Z'; WhenChanged = '2026-01-01T00:00:00Z'; Certificates = @($s.Cert); CertificateErrors = @() } })
        $ad = @(foreach ($r in $Roots) {
                $cn = Get-MspkiCommonName -DistinguishedName $r.Subject
                [pscustomobject]@{ Source = 'AD:CertificationAuthorities'; ObjectName = $cn; Certificate = $r }
                [pscustomobject]@{ Source = 'AD:AIA'; ObjectName = $cn; Certificate = $r } })
        $entries = @(Merge-MspkiCACertificate -EnterpriseCAs $cas -CAProperties @{} -AdEntries $ad -Now $N)
        $inv = [pscustomobject][ordered]@{ AdRead = $true; Templates = @(); EnterpriseCAs = @($cas | ForEach-Object { ConvertTo-MspkiEnterpriseCAExport -CA $_ })
            CACertificates = @($entries | ForEach-Object { ConvertTo-MspkiCACertificateExport -Entry $_ }) }
        $inv | Add-Member -NotePropertyName Hierarchy -NotePropertyValue (Get-MspkiCaHierarchy -Inventory $inv)
        if ($Refused) {
            Mock Invoke-MspkiTimeLimitedScript { [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 20; Errors = @(); Output = @(@{ Outcome = 'Denied'; Detail = 'Access is denied.'; ActiveCa = ''; Values = $null }) } }
            Reset-MspkiProbeCache
            $inv | Add-Member -NotePropertyName CaSettings -NotePropertyValue @(foreach ($c in $cas) { New-MspkiCaSettingSummary -CA $c -Configuration (Get-MspkiCaConfiguration -CA $c) })
        }
        Add-MspkiInventoryToEntityGraph -Inventory $inv
        $g = Get-MspkiEntityGraphExport
        $ri = [pscustomobject]@{ ComputerName = 'WS10'; StartedUtc = $N.ToString('yyyy-MM-ddTHH:mm:ssZ'); OSVersion = '10.0.26100.0'; ToolVersion = '0.1.0'; IsAdmin = $true; UserContext = 'CORP\pkiadmin' }
        Set-MspkiOutputFolder -Path (Split-Path -Parent $P)
        [void](Export-MspkiJson -Path $P -RunInfo $ri -Inventory $inv -Findings @() -ExitCode 0 -Graph $g)
        Read-MspkiResultsJson -Path $P
    }
}

# A results file written by the product on a computer without a directory: $My = its machine store, $Trusted = its trusted roots.
$script:FileOf = {
    param([object[]]$My = @($script:cRoot.Public), [object[]]$Trusted = @($script:cRoot.Public), [string]$Computer = 'ROOTCA01', [object[]]$User = @(), [int]$AgeDays = 3)
    $p = Join-Path $TestDrive ('real-{0}.json' -f [guid]::NewGuid().ToString('N'))
    $script:LastFindings = InModuleScope MspkiHealthCheck -Parameters @{ My = $My; Trusted = $Trusted; User = $User; Computer = $Computer; P = $p; N = $script:Now; Age = $AgeDays } {
        param($My, $Trusted, $User, $Computer, $P, $N, $Age)
        Reset-MspkiEntityGraph
        Mock Read-MspkiLocalStore {
            $c = $(if ($Name -eq 'My' -and $Location -eq 'LocalMachine') { $My } elseif ($Name -eq 'My') { $User } elseif ($Name -eq 'Root') { $Trusted } else { @() })
            [pscustomobject]@{ Store = ('Cert:\{0}\{1}' -f $Location, $Name); Certificates = @($c); Error = $null }
        }
        Mock Get-MspkiEnterpriseStoreThumbprint { [pscustomobject]@{ Store = $Name; Thumbprints = @(); Exists = $false; Error = $null } }
        Mock Get-MspkiLifecycleEvent { [pscustomobject]@{ Events = @(); Logs = @([pscustomobject]@{ Name = 'Lifecycle-System'; Read = $true; Count = 0; Error = $null }) } }
        Mock Get-MspkiEnrollmentEvent { [pscustomobject]@{ Events = @(); Read = $true; Error = $null } }
        Mock Get-MspkiEnrollmentPolicyState { [pscustomobject]@{ TemplateCache = @(); AutoEnrollment = @(); RdpTemplate = [pscustomobject]@{ Path = 'HKLM\y'; Template = ''; Error = $null } } }
        $inv = [pscustomobject]@{ AdRead = $false; Templates = @(); CACertificates = @(); EnterpriseCAs = @() }
        $f = @(Invoke-MspkiLocalEvidenceAnalysis -Inventory $inv)
        $g = Get-MspkiEntityGraphExport
        $inv | Add-Member -NotePropertyName LocalCertificates -NotePropertyValue (Get-MspkiLocalCertificateList -Graph $g)
        $ri = [pscustomobject]@{ ComputerName = $Computer; StartedUtc = $N.AddDays(-$Age).ToString('yyyy-MM-ddTHH:mm:ssZ'); OSVersion = '10.0.20348.0'; ToolVersion = '0.1.0'; IsAdmin = $true; UserContext = ($Computer + '\Administrator') }
        Set-MspkiOutputFolder -Path (Split-Path -Parent $P)
        [void](Export-MspkiJson -Path $P -RunInfo $ri -Inventory $inv -Findings $f -ExitCode 3 -Graph $g)
        , $f
    }
    return $p
}

# An edit of a file the product wrote: the change must change the file.
$script:Edit = { param([string]$Path, [scriptblock]$Change) $t = [IO.File]::ReadAllText($Path); $n = & $Change $t; $n | Should -Not -BeExactly $t -Because 'the edit must change the file'; [IO.File]::WriteAllText($Path, $n, (New-Object Text.UTF8Encoding($false))); return $Path }
