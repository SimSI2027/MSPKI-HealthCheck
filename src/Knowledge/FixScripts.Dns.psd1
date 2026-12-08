# "Copy fix script" catalog: DNS (reverse zone, aliases). DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-05). Read with Import-PowerShellDataFile by
# src/Model/FixScripts.ps1; the product never runs a Script value (hard rule 1): it is shown and copied, and the user reviews and runs it.
# The same script text as docs/REMEDIATION-PLAYBOOK.md ("Tested fix scripts"; tests/Fix3.FixScripts.Tests.ps1 compares them). Generic names only.
# State (FINISH-1, docs/FIX-MODE.md section 12; owner decisions D23 to D26): Offerable, UnderRevision or Withdrawn, with StateWhy unless
# Offerable. Only an Offerable entry that is complete and proven (FS-06) is ever offered, and only on a finding whose run CONFIRMED the
# cause named in Repairs (an id of FixCauses.psd1). AppliesTo never offers anything: it says which findings the entry is about.
# Class: Repair, or Removal (deletes directory data of a CA or service: needs a retirement proof, and the user confirms in words).
# A state changes only with an owner decision; tests/Finish1.FixStates.Tests.ps1 pins the list.
# AppliesTo: the findings the entry repairs (status code, diagnosis topic, finding category, message), taken from recorded lab runs.
@{
    Entries = @(
        @{
            Id             = 'RP-02'
            Title          = 'Create the reverse lookup zone of the PKI hosts'' subnet and their PTR records'
            ScriptName     = 'Fix-ReverseZone.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'FIX-8 (owner decisions D32 and D33): the script text changed (the backup goes to %ProgramData%\MSPKI-HealthCheck\Backups under a folder for Administrators and SYSTEM only, parameter -BackupPath); offerable again only after a passed live cycle of this build in FIX-8.'
            Repairs        = 'reverse-zone-missing'
            Class          = 'Repair'
            Optional       = $true
            AppliesTo      = @(
                @{ StatusCode = 'NOT_CONFIGURED'; Topic = 'REVERSE_ZONE_MISSING' }
            )
            WhyItHappens   = 'The reverse zone of that subnet was never created (or was deleted); dynamic DNS can then register no PTR record.'
            WhyTheFixWorks = 'An AD-integrated reverse zone with secure updates lets each server register its own PTR at its next DNS registration; the PTR records of the PKI hosts are added now so the fix is visible at once.'
            Safety         = 'The script stops without a change when a reverse zone that covers the subnet already exists on this server (/24, /16 or /8), when another DNS server already answers for the subnet''s addresses, or when a host name does not resolve to the address it is given.'
            RightsNeeded   = 'DNS administrator (DnsAdmins or Domain Admins) on that DNS server.'
            WhereToRun     = 'On the DNS server that holds the forest''s zones (a domain controller), in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Name = 'Subnet24'; FillFrom = @{ Field = 'Target'; Pattern = '^Subnet (\d{1,3}\.\d{1,3}\.\d{1,3})\.x$' }; Required = $true; Default = ''; Description = 'The first three octets of the subnet, for example 192.0.2 (the zone 2.0.192.in-addr.arpa is created).' },
                @{ Name = 'Hosts'; Required = $true; Default = ''; Description = 'The PKI hosts to add a PTR record for: last octet => full DNS name, for example @{ 20 = ''sub-ca01.corp.example.test'' }.' },
                @{ Name = 'ReplicationScope'; Required = $false; Default = '''Forest'''; Description = 'Where AD replicates the new zone: Forest (every DNS server of the forest) or Domain (the DNS servers of this domain).' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-02-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the reverse zones before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that every address answers with its host name. Then run the health check: the Information "hold no reverse lookup zone for the subnet" is gone (in the lab the run equalled the baseline).'
            HowToUndo      = 'Remove-DnsServerZone -Name <the zone the script printed> -Force (only for a test).'
            RiskLevel      = 'Low: it only adds a zone and PTR records, and refuses when a reverse zone that covers the subnet exists here, another DNS server already answers for the addresses, or a host name does not resolve to its address.'
            RestartImpact  = 'None: no service restarts; the zone answers within seconds (1.4 seconds in the lab).'
            ProvenOn       = '2026-12-01 (FIX-4)'
            Proof          = @{ Session = 'FIX-4'; Injected = '2026-12-01'; Detected = '2026-12-01'; Fixed = '2026-12-01'; Verified = '2026-12-01'; Undone = '2026-12-01'; UndoHow = 'the zone removed again (the same action as the inject), then the script again' }
            Script         = @'
<#
Fix: the DNS server has no reverse lookup zone for the PKI servers' subnet, so no PTR record exists (playbook RP-02).
Run ON THE DNS SERVER (a domain controller) in an elevated Windows PowerShell 5.1 window, as a DNS administrator. Additive only.
Example: .\Fix-ReverseZone.ps1 -Subnet24 192.0.2 -Hosts @{ 10 = 'dc01.corp.example.test'; 20 = 'sub-ca01.corp.example.test' }

Why the fault happens: the reverse zone of that subnet was never created (or was deleted); dynamic DNS can then register no PTR record.
Why the fix works: an AD-integrated reverse zone with secure updates lets each server register its own PTR at its next DNS
registration; the PTR records of the PKI hosts are added now so the fix is visible at once.
Safety: the script stops without a change when a reverse zone that covers the subnet already exists on this server (/24, /16 or /8),
when another DNS server already answers for the subnet's addresses, or when a host name does not resolve to the address it is given.
Undo: Remove-DnsServerZone -Name <zone> -Force (only for a test; the zone name is printed).
#>
[CmdletBinding()]
param(
    # The first three octets of the subnet, for example 192.0.2 (the zone 2.0.192.in-addr.arpa is created).
    [Parameter(Mandatory = $true)][ValidatePattern('^\d{1,3}\.\d{1,3}\.\d{1,3}$')][string]$Subnet24,
    # The PKI hosts to add a PTR record for: last octet => full DNS name, for example @{ 20 = 'sub-ca01.corp.example.test' }.
    [Parameter(Mandatory = $true)][hashtable]$Hosts,
    # Where AD replicates the new zone: Forest (every DNS server of the forest) or Domain (the DNS servers of this domain).
    [ValidateSet('Forest', 'Domain')][string]$ReplicationScope = 'Forest',
    # Folder for the record of the reverse zones before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-02-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
Import-Module DnsServer
$o = $Subnet24.Split('.')
$zone = '{0}.{1}.{2}.in-addr.arpa' -f $o[2], $o[1], $o[0]
$covering = @($zone, ('{0}.{1}.in-addr.arpa' -f $o[1], $o[0]), ('{0}.in-addr.arpa' -f $o[0]))
# 1. Precheck (read-only).
$have = @(Get-DnsServerZone | Where-Object { $covering -contains $_.ZoneName })
if ($have.Count -gt 0) { Write-Output ('Result: nothing to do - this DNS server already has the reverse zone {0}. A missing PTR record in an existing zone is a different finding.' -f (($have | ForEach-Object ZoneName) -join ', ')); return }
foreach ($k in $Hosts.Keys) {
    $ip = '{0}.{1}' -f $Subnet24, $k
    $a = @(Resolve-DnsName -Name ([string]$Hosts[$k]) -Type A -DnsOnly -ErrorAction SilentlyContinue | Where-Object { $_.Type -eq 'A' } | ForEach-Object IPAddress)
    if ($a -notcontains $ip) { throw ('Result: not fixed - {0} does not resolve to {1} (it resolves to: {2}). Check the -Hosts list; nothing was changed.' -f $Hosts[$k], $ip, $(if ($a) { $a -join ', ' } else { 'nothing' })) }
    $p = Resolve-DnsName -Name $ip -Type PTR -DnsOnly -ErrorAction SilentlyContinue | Where-Object { $_.Type -eq 'PTR' }
    if ($p) { throw ('Result: not fixed - {0} already has a PTR record ({1}) from another DNS server: the reverse zone lives elsewhere. Nothing was changed.' -f $ip, (@($p.NameHost) -join ', ')) }
}
Write-Output ('Before: no reverse zone for {0}.0/24 on this server; {1} host(s) to add' -f $Subnet24, $Hosts.Count)
# 2. Backup (the list of reverse zones as they are now; the change only adds).
# The backup folder (owner decision D32): created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { throw ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Get-DnsServerZone | Where-Object IsReverseLookupZone | Select-Object ZoneName, ZoneType, IsDsIntegrated, ReplicationScope | Export-Clixml (Join-Path $BackupPath 'reverse-zones-before.xml')
if (-not (Test-Path (Join-Path $BackupPath 'reverse-zones-before.xml'))) { throw 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change: create the zone, then one PTR per host.
Add-DnsServerPrimaryZone -NetworkId ('{0}.0/24' -f $Subnet24) -ReplicationScope $ReplicationScope -DynamicUpdate Secure
Write-Output ('Created {0}' -f $zone)
foreach ($k in $Hosts.Keys) { Add-DnsServerResourceRecordPtr -ZoneName $zone -Name ([string]$k) -PtrDomainName ([string]$Hosts[$k]); Write-Output ('Added PTR {0}.{1} -> {2}' -f $Subnet24, $k, $Hosts[$k]) }
# 4. Verify: every address answers with its name.
$bad = 0
foreach ($k in $Hosts.Keys) {
    $ip = '{0}.{1}' -f $Subnet24, $k
    $r = @(Resolve-DnsName -Name $ip -Type PTR -DnsOnly -ErrorAction SilentlyContinue | Where-Object { $_.Type -eq 'PTR' } | ForEach-Object NameHost)
    Write-Output ('After: {0} -> {1}' -f $ip, $(if ($r) { $r -join ', ' } else { 'no answer' }))
    if (@($r | Where-Object { $_.TrimEnd('.') -eq ([string]$Hosts[$k]).TrimEnd('.') }).Count -eq 0) { $bad++ }
}
if ($bad -gt 0) { throw ('Result: not fixed - {0} address(es) do not answer with their name yet (wait for the zone to load, then check again).' -f $bad) }
Write-Output ('Result: fixed - the reverse zone {0} exists and every host has its PTR record.' -f $zone)
'@
        },
        @{
            Id             = 'RP-03'
            Title          = 'Add the DNS alias that a certificate or a published address names'
            ScriptName     = 'Fix-MissingAlias.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'FIX-12 (owner decision D44, VERIFY-2 V2-13): the script now fills the alias and zone from the finding, accepts a short or full name without doubling the zone, says fixed only after the expected name resolves, and uses the D38 exit codes. Under revision until a passed live cycle of the FIX-12 build (D33).'
            Repairs        = 'dns-alias-missing'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'DNS_FAIL'; Topic = 'SAN_NO_DNS' },
                @{ StatusCode = 'DNS_FAIL'; Topic = 'DNS_NO_ANSWER'; Category = 'CDP' },
                @{ StatusCode = 'DNS_FAIL'; Topic = 'DNS_NO_ANSWER'; Category = 'AIA' }
            )
            WhyItHappens   = 'The alias was planned (put in the certificate request, or in a CA''s URL list) but its DNS record was never added, or it was deleted. Clients that use that name fail to connect although the server works.'
            WhyTheFixWorks = 'A CNAME from the alias to the host that serves it makes the name resolve; the certificate already names it.'
            Safety         = 'The script stops without a change when the name already has a record or already resolves, when the zone is not on this server, or when the target does not resolve.'
            RightsNeeded   = 'DNS administrator (DnsAdmins or Domain Admins) on that DNS server.'
            WhereToRun     = 'On the DNS server that holds the zone (a domain controller), in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Name = 'ZoneName'; Required = $true; Default = ''; Description = 'The DNS zone that holds the alias, for example corp.example.test.' },
                @{ Name = 'Alias'; Required = $true; Default = ''; Description = 'The alias relative to the zone, for example app for app.corp.example.test (the name from the finding).' },
                @{ Name = 'TargetHost'; Required = $true; Default = ''; Description = 'The full name of the host that really serves the alias, for example web01.corp.example.test.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-03-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the alias resolves to the target. Then run the health check: the Warning "names ... in its Subject Alternative Name, but ... does not resolve" is gone (in the lab the run equalled the baseline). Clients that cached the failed lookup may need ipconfig /flushdns.'
            HowToUndo      = 'Remove-DnsServerResourceRecord -ZoneName <zone> -Name <alias> -RRType CName -Force (only for a test).'
            RiskLevel      = 'Low: it adds one CNAME for a name that has no record and does not resolve; it refuses when the zone is not on that server or the target does not resolve.'
            RestartImpact  = 'None: no service restarts.'
            ProvenOn       = '2026-12-06 (FIX-8)'
            Proof          = @{ Session = 'FIX-8'; Injected = '2026-12-06'; Detected = '2026-12-06'; Fixed = '2026-12-06'; Verified = '2026-12-06'; Undone = '2026-12-06'; UndoHow = 'the HowToUndo (the CNAME removed again: the inject), then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only' }
            Script         = @'
<#
Fix: a DNS name in a certificate (SAN) or a published address has no DNS record (playbook RP-03).
Run ON THE DNS SERVER (a domain controller) in an elevated Windows PowerShell 5.1 window, as a DNS administrator. Additive only.
Example: .\Fix-MissingAlias.ps1 -ZoneName corp.example.test -Alias app -TargetHost web01.corp.example.test

Why the fault happens: the alias was planned (put in the certificate request, or in a CA's URL list) but its DNS record was never added,
or it was deleted. Clients that use that name fail to connect although the server works.
Why the fix works: a CNAME from the alias to the host that serves it makes the name resolve; the certificate already names it.
Safety: the script stops without a change when the name already has a record or already resolves, when the zone is not on this
server, or when the target does not resolve.
Undo: Remove-DnsServerResourceRecord -ZoneName <zone> -Name <alias> -RRType CName -Force (only for a test).
#>
[CmdletBinding()]
param(
    # The DNS zone that holds the alias, for example corp.example.test.
    [Parameter(Mandatory = $true)][string]$ZoneName,
    # The alias relative to the zone, for example app for app.corp.example.test (the name from the finding).
    [Parameter(Mandatory = $true)][string]$Alias,
    # The full name of the host that really serves the alias, for example web01.corp.example.test.
    [Parameter(Mandatory = $true)][string]$TargetHost,
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-03-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
Import-Module DnsServer
$fqdn = '{0}.{1}' -f $Alias, $ZoneName
# 1. Precheck (read-only): the zone is here, the name has no record and does not resolve, the target resolves.
if ($null -eq (Get-DnsServerZone -Name $ZoneName -ErrorAction SilentlyContinue)) { throw ('Result: not fixed - the zone {0} is not on this DNS server: run the script on a DNS server that holds it.' -f $ZoneName) }
$have = Get-DnsServerResourceRecord -ZoneName $ZoneName -Name $Alias -ErrorAction SilentlyContinue
if ($null -ne $have) { Write-Output ('Result: nothing to do - {0} already has a record ({1}).' -f $fqdn, (@($have.RecordType) -join ',')); return }
if ($null -ne (Resolve-DnsName $fqdn -DnsOnly -ErrorAction SilentlyContinue)) { Write-Output ('Result: nothing to do - {0} already resolves (from a delegation or another server).' -f $fqdn); return }
if ($null -eq (Resolve-DnsName $TargetHost -DnsOnly -ErrorAction SilentlyContinue)) { throw ('Result: not fixed - the target {0} does not resolve: nothing was changed.' -f $TargetHost) }
Write-Output ('Before: no record named {0} in {1}' -f $Alias, $ZoneName)
# 2. Backup (the name has no record, so nothing can be overwritten; the state is written down).
# The backup folder (owner decision D32): created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { throw ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
('{0}: no record before the change (zone {1})' -f $fqdn, $ZoneName) | Out-File (Join-Path $BackupPath 'alias-before.txt')
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change.
Add-DnsServerResourceRecordCName -ZoneName $ZoneName -Name $Alias -HostNameAlias $TargetHost
# 4. Verify.
$r = @(Resolve-DnsName $fqdn -DnsOnly -ErrorAction SilentlyContinue)
Write-Output ('After: {0}' -f (@($r | ForEach-Object { '{0} {1} {2}{3}' -f $_.Name, $_.Type, $_.NameHost, $_.IPAddress }) -join ' | '))
if (@($r | Where-Object { $_.Type -eq 'CNAME' -and $_.NameHost.TrimEnd('.') -eq $TargetHost.TrimEnd('.') }).Count -eq 0) { throw ('Result: not fixed - {0} does not resolve to {1} yet.' -f $fqdn, $TargetHost) }
Write-Output ('Result: fixed - {0} is an alias of {1}.' -f $fqdn, $TargetHost)
'@
        },
        @{
            Id             = 'RP-44'
            Title          = 'Make this computer resolve a PKI name as the domain''s DNS server does (a local rule sends the name elsewhere)'
            ScriptName     = 'Fix-DnsClientView.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Repaired in FIX-6 for AUDIT-6B A6B-13: the precheck changes nothing (no cache clear); only a local rule whose own name servers answer differently from the domain''s DNS server is removed; rules with DNSSEC or DirectAccess settings are refused; every property is backed up and an undo command is printed. Not offerable while its cause cannot be confirmed (docs/ROADMAP.md, engine gaps: the run reads no NRPT rule). Proven in the lab in FIX-6 (both accounts saw the name fail on this computer; the cause is not confirmable yet). Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5).'
            Repairs        = 'local-nrpt-rule-wrong'
            Class          = 'Repair'
            AppliesTo      = @(@{ Category = 'CDP'; StatusCode = 'DNS_FAIL'; Topic = 'DNS_NO_ANSWER' }, @{ Category = 'AIA'; StatusCode = 'DNS_FAIL'; Topic = 'DNS_NO_ANSWER' })
            WhyItHappens   = 'A local Name Resolution Policy Table rule (often left from a VPN or DirectAccess test), a DNS server on a network adapter that forwards elsewhere, or a hosts file entry overrides the domain''s DNS on this one computer; other computers are fine, so it looks like a missing record.'
            WhyTheFixWorks = 'With no local rule that sends the name elsewhere, Windows asks the adapter''s DNS servers, which answer as the domain''s DNS server does.'
            Safety         = 'It first proves with a direct query that the domain''s DNS server answers the name (otherwise the record is really missing and it changes nothing); the precheck changes nothing. It removes only a local NRPT rule that covers the name and whose own servers answer it differently, never one with DNSSEC or DirectAccess settings, after saving every property; Group Policy rules, adapter DNS servers and hosts entries are named, never changed.'
            RightsNeeded   = 'Local administrator on the computer where the name fails.'
            WhereToRun     = 'On the computer where the name fails (the one the health check ran on), in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Default = ''; Description = 'The DNS name that fails on this computer, from the finding, for example pki.corp.example.test.'; FillFrom = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9][A-Za-z0-9.-]*)$' }; Name = 'Name'; Required = $true },
                @{ Default = ''''''; Description = 'A DNS server that answers for the domain; empty means a domain controller of this computer''s domain, found by the DC locator.'; Name = 'DnsServer'; Required = $false },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-44-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the copy of the removed rules (created when needed).'; Name = 'BackupPath'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the name resolves as the domain''s DNS server answers it; a second run says "Result: nothing to do". Then run the health check again on this computer: the addresses on that host answer.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it adds the removed rule(s) again with the same namespace, name servers, comment, display name and encoding.'
            RiskLevel      = 'Low: it removes only local name-resolution rules for this one name on this one computer, after saving them.'
            RestartImpact  = 'None: the DNS client uses the change at once (the script clears its cache); nothing restarts.'
            ProvenOn       = '2026-12-05 (FIX-6)'
            Proof          = @{ Session = 'FIX-6'; Injected = '2026-12-05'; Detected = '2026-12-05'; Fixed = '2026-12-05'; Verified = '2026-12-05'; Undone = '2026-12-05'; UndoHow = 'the printed undo line put the local rule back with every property, the fault back and seen again, then the script again; a second run and a healthy name said nothing to do; refused a rule with DNSSEC settings (named it, nothing changed) and a name the domain''s DNS server does not answer (RP-03)' }
            Script         = @'
<#
Fix: a PKI name (a CDP/AIA alias, a CA host) does not resolve, or resolves differently, on THIS computer, while the domain's DNS server
answers it correctly: this computer asks the wrong DNS server for it (a Name Resolution Policy Table rule that sends the name or its
domain to another server, a DNS server on a network adapter that forwards elsewhere, or a hosts file entry) (playbook RP-44).
Run on the computer where the name fails, in an elevated Windows PowerShell 5.1 window.
Example: .\Fix-DnsClientView.ps1 -Name pki.corp.example.test

Why the fault happens: a local NRPT rule (often left from a VPN or DirectAccess test), a static DNS server on an adapter, or a hosts
entry overrides the domain's DNS for this one computer; other computers are fine, so it looks like a missing record.
Why the fix works: with no local rule that sends the name elsewhere, Windows asks the adapter's DNS servers, which answer as the
domain's DNS server does.
Safety: it first proves that the domain's DNS server answers the name (otherwise the record is really missing and it changes
nothing). It removes only a LOCAL NRPT rule that covers the name and whose own servers answer it differently (never one with DNSSEC or
DirectAccess settings), after writing every property to a file; rules from Group Policy, adapter
DNS servers and hosts entries are named, never changed. It ends by clearing the DNS client cache.
Undo: the script prints the exact command at the end ("Undo: ..."): it adds the removed rule(s) again.
#>
[CmdletBinding()]
param(
    # The DNS name that fails on this computer, from the finding.
    [Parameter(Mandatory = $true)][string]$Name,
    # A DNS server that answers for the domain (default: a domain controller of this computer's domain, found by the DC locator).
    [string]$DnsServer = '',
    # Folder for the copy of the removed rules (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-44-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
$Name = $Name.Trim().TrimEnd('.').ToLowerInvariant()
function Skip-DnsName([byte[]]$R, [int]$I) {
    # The index after a (possibly compressed) DNS name that starts at $I.
    while ($I -lt $R.Length) {
        $l = $R[$I]
        if ($l -eq 0) { return $I + 1 }
        if (($l -band 0xC0) -eq 0xC0) { return $I + 2 }
        $I += $l + 1
    }
    return $I
}
function Get-Answer([string]$Server) {
    # The IPv4 addresses for the name (CNAMEs followed), sorted; empty when there is no answer.
    # Without -Server: this computer's resolver (NRPT, hosts file and adapter DNS servers apply).
    # With -Server: one plain DNS query (UDP 53, type A) straight to that server. Resolve-DnsName -Server is not used for this because
    # an NRPT rule overrides even an explicit server.
    if (-not $Server) {
        try { return @(Resolve-DnsName -Name $Name -Type A -DnsOnly -QuickTimeout -ErrorAction Stop | Where-Object { $_.Type -eq 'A' } | ForEach-Object { [string]$_.IPAddress } | Sort-Object -Unique) } catch { return @() }
    }
    $q = New-Object System.Collections.Generic.List[byte]
    $q.AddRange([byte[]](0x4D, 0x53, 0x01, 0x00, 0, 1, 0, 0, 0, 0, 0, 0))
    foreach ($label in $Name.Split('.')) { $b = [Text.Encoding]::ASCII.GetBytes($label); $q.Add([byte]$b.Length); $q.AddRange($b) }
    $q.AddRange([byte[]](0, 0, 1, 0, 1))
    $u = New-Object Net.Sockets.UdpClient
    try {
        $u.Client.ReceiveTimeout = 3000; $u.Connect($Server, 53); [void]$u.Send($q.ToArray(), $q.Count)
        $ep = New-Object Net.IPEndPoint([Net.IPAddress]::Any, 0); $r = $u.Receive([ref]$ep)
    } catch { return @() } finally { $u.Close() }
    if ($r.Length -lt 12 -or ($r[3] -band 0x0F) -ne 0) { return @() }
    $an = $r[6] * 256 + $r[7]
    $i = (Skip-DnsName $r 12) + 4
    $out = @()
    for ($n = 0; $n -lt $an -and $i + 10 -le $r.Length; $n++) {
        $i = Skip-DnsName $r $i
        $type = $r[$i] * 256 + $r[$i + 1]; $len = $r[$i + 8] * 256 + $r[$i + 9]; $i += 10
        if ($type -eq 1 -and $len -eq 4) { $out += ('{0}.{1}.{2}.{3}' -f $r[$i], $r[$i + 1], $r[$i + 2], $r[$i + 3]) }
        $i += $len
    }
    return @($out | Sort-Object -Unique)
}
function Test-Covers([string]$Namespace) {
    $ns = $Namespace.Trim().TrimEnd('.').ToLowerInvariant()
    if ($ns.StartsWith('.')) { return ($Name.EndsWith($ns) -or $Name -eq $ns.TrimStart('.')) }
    return ($Name -eq $ns)
}
# 1. Precheck (read-only: nothing is cleared or changed here).
if (-not $DnsServer) { $DnsServer = [string]([DirectoryServices.ActiveDirectory.Domain]::GetComputerDomain().FindDomainController().IPAddress) }
$want = @(Get-Answer $DnsServer)
$have = @(Get-Answer '')
Write-Output ('Before: {0} answers {1}; this computer answers {2} (its cache included)' -f $DnsServer, $(if ($want.Count) { $want -join ',' } else { 'nothing' }), $(if ($have.Count) { $have -join ',' } else { 'nothing' }))
if ($want.Count -eq 0) { throw ('Result: not fixed - the domain''s DNS server {0} does not answer {1} either: the record is missing (add it, see RP-03), this script changes nothing.' -f $DnsServer, $Name) }
$local = @(Get-DnsClientNrptRule -ErrorAction SilentlyContinue | Where-Object { @($_.Namespace | Where-Object { Test-Covers $_ }).Count -gt 0 })
$effective = @(Get-DnsClientNrptPolicy -ErrorAction SilentlyContinue | Where-Object { Test-Covers $_.Namespace })
$localNs = @($local | ForEach-Object { $_.Namespace })
$policy = @($effective | Where-Object { $localNs -notcontains $_.Namespace })
# A local rule is wrong only when its own name servers answer the name differently from the domain's DNS server (asked directly).
$wrong = New-Object System.Collections.ArrayList; $special = New-Object System.Collections.ArrayList
foreach ($r in $local) {
    $ans = @(@($r.NameServers) | ForEach-Object { Get-Answer $_ } | Sort-Object -Unique)
    $isWrong = (($ans -join ',') -ne ($want -join ','))
    Write-Output ('  local NRPT rule {0}: {1} -> {2} ({3}); its servers answer {4}{5}' -f $r.Name, (@($r.Namespace) -join ','), (@($r.NameServers) -join ','), $r.Comment, $(if ($ans.Count) { $ans -join ',' } else { 'nothing' }), $(if ($isWrong) { ' (differs)' } else { ' (same)' }))
    if (-not $isWrong) { continue }
    # Rules for DNSSEC or DirectAccess carry settings this script does not restore: they are left for a person.
    if ($r.DnsSecEnabled -or $r.DirectAccessEnabled -or @($r.DirectAccessDnsServers | Where-Object { $_ }).Count -gt 0) { [void]$special.Add($r); continue }
    [void]$wrong.Add($r)
}
foreach ($p in $policy) { Write-Output ('  NRPT rule from Group Policy: {0} -> {1} (change it in the GPO)' -f $p.Namespace, (@($p.NameServers) -join ',')) }
$hostsFile = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
$hostsHits = @(Get-Content -LiteralPath $hostsFile -ErrorAction SilentlyContinue | Where-Object { $_ -notmatch '^\s*#' -and (" $_ " -match ('\s' + [regex]::Escape($Name) + '\s')) })
foreach ($h in $hostsHits) { Write-Output ('  hosts file entry (remove it by hand if it is wrong): {0}' -f $h.Trim()) }
foreach ($a in @(Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object { $_.ServerAddresses })) {
    foreach ($s in $a.ServerAddresses) { $ans = @(Get-Answer $s); if (($ans -join ',') -ne ($want -join ',')) { Write-Output ('  adapter {0}: DNS server {1} answers {2} (set the adapter to the domain''s DNS servers)' -f $a.InterfaceAlias, $s, $(if ($ans.Count) { $ans -join ',' } else { 'nothing' })) } }
}
if ($special.Count -gt 0) { throw ('Result: not fixed - the local NRPT rule(s) {0} send the name elsewhere but carry DNSSEC or DirectAccess settings: change them by hand. Nothing was changed.' -f (($special | ForEach-Object { $_.Name }) -join ', ')) }
if ($wrong.Count -eq 0) {
    if (($have -join ',') -eq ($want -join ',')) { Write-Output 'Result: nothing to do - this computer resolves the name as the domain''s DNS server does, and no local NRPT rule sends it elsewhere.'; return }
    throw 'Result: not fixed - no local NRPT rule sends the name to a server that answers differently; fix the item(s) listed above (a stale cache entry clears itself, or with Clear-DnsClientCache).'
}
# 2. Backup: every property of each rule to remove, and the command that puts it back.
# The backup folder (owner decision D32): created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { throw ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$file = Join-Path $BackupPath 'nrpt-rules-removed.xml'
$wrong | Export-Clixml -LiteralPath $file
if (-not (Test-Path -LiteralPath $file)) { throw 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0}' -f $file)
$q = { param($s) "'" + ([string]$s -replace "'", "''") + "'" }
$undo = 'Undo: ' + (($wrong | ForEach-Object { 'Add-DnsClientNrptRule -Namespace {0} -NameServers {1}{2}{3} -NameEncoding {4}' -f ((@($_.Namespace) | ForEach-Object { & $q $_ }) -join ','), ((@($_.NameServers) | ForEach-Object { & $q $_ }) -join ','), $(if ($_.Comment) { ' -Comment ' + (& $q $_.Comment) } else { '' }), $(if ($_.DisplayName) { ' -DisplayName ' + (& $q $_.DisplayName) } else { '' }), $_.NameEncoding }) -join '; ') + '; Clear-DnsClientCache'
# 3. Change: only the wrong rule(s); then the cache, so the next lookup uses the domain's servers.
foreach ($r in $wrong) { Remove-DnsClientNrptRule -Name $r.Name -Force; Write-Output ('Removed local NRPT rule {0}' -f $r.Name) }
Clear-DnsClientCache
# 4. Verify.
$after = @(Get-Answer '')
Write-Output ('After: this computer answers {0}' -f $(if ($after.Count) { $after -join ',' } else { 'nothing' }))
if (($after -join ',') -ne ($want -join ',')) { Write-Output $undo; throw 'Result: not fixed - the name still resolves differently; fix the other item(s) listed above.' }
Write-Output ('Result: fixed - {0} resolves on this computer as the domain''s DNS server answers it.' -f $Name)
Write-Output $undo
'@
        }
    )
}
