# "Copy fix script" catalog: DNS (reverse zone, aliases). DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-05). Read with Import-PowerShellDataFile by
# src/Model/FixScripts.ps1; the product never runs a Script value (hard rule 1): it is shown and copied, and the user reviews and runs it.
# The same script text as docs/REMEDIATION-PLAYBOOK.md ("Tested fix scripts"; tests/Fix3.FixScripts.Tests.ps1 compares them). Generic names only.
# Offerable (FIX-4, REQUIREMENTS FS-06): only an entry marked Offerable that is complete, mapped to a finding the product really emitted in
# the lab, and proven by inject, detect, fix, verify and undo (Proof dates) is ever attached to a finding; the others say why in NotOfferableWhy.
# AppliesTo: the findings the entry repairs (status code, diagnosis topic, finding category, message), taken from recorded lab runs.
@{
    Entries = @(
        @{
            Id             = 'RP-02'
            Title          = 'Create the reverse lookup zone of the PKI hosts'' subnet and their PTR records'
            ScriptName     = 'Fix-ReverseZone.ps1'
            Offerable      = $true
            NotOfferableWhy = ''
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
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''ReverseZoneFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the reverse zones before the change (created when needed).' }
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
    [string]$BackupFolder = (Join-Path $env:TEMP ('ReverseZoneFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
Get-DnsServerZone | Where-Object IsReverseLookupZone | Select-Object ZoneName, ZoneType, IsDsIntegrated, ReplicationScope | Export-Clixml (Join-Path $BackupFolder 'reverse-zones-before.xml')
if (-not (Test-Path (Join-Path $BackupFolder 'reverse-zones-before.xml'))) { throw 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupFolder)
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
            Offerable      = $true
            NotOfferableWhy = ''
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
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''AliasFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the state before the change (created when needed).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the alias resolves to the target. Then run the health check: the Warning "names ... in its Subject Alternative Name, but ... does not resolve" is gone (in the lab the run equalled the baseline). Clients that cached the failed lookup may need ipconfig /flushdns.'
            HowToUndo      = 'Remove-DnsServerResourceRecord -ZoneName <zone> -Name <alias> -RRType CName -Force (only for a test).'
            RiskLevel      = 'Low: it adds one CNAME for a name that has no record and does not resolve; it refuses when the zone is not on that server or the target does not resolve.'
            RestartImpact  = 'None: no service restarts.'
            ProvenOn       = '2026-12-01 (FIX-4)'
            Proof          = @{ Session = 'FIX-4'; Injected = '2026-12-01'; Detected = '2026-12-01'; Fixed = '2026-12-01'; Verified = '2026-12-01'; Undone = '2026-12-01'; UndoHow = 'the record removed again (the same action as the inject), then the script again'; Note = 'second fault proven the same day: the publication alias of the second hierarchy removed (DNS_NO_ANSWER on CDP and AIA)' }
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
    [string]$BackupFolder = (Join-Path $env:TEMP ('AliasFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
('{0}: no record before the change (zone {1})' -f $fqdn, $ZoneName) | Out-File (Join-Path $BackupFolder 'alias-before.txt')
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change.
Add-DnsServerResourceRecordCName -ZoneName $ZoneName -Name $Alias -HostNameAlias $TargetHost
# 4. Verify.
$r = @(Resolve-DnsName $fqdn -DnsOnly -ErrorAction SilentlyContinue)
Write-Output ('After: {0}' -f (@($r | ForEach-Object { '{0} {1} {2}{3}' -f $_.Name, $_.Type, $_.NameHost, $_.IPAddress }) -join ' | '))
if (@($r | Where-Object { $_.Type -eq 'CNAME' -and $_.NameHost.TrimEnd('.') -eq $TargetHost.TrimEnd('.') }).Count -eq 0) { throw ('Result: not fixed - {0} does not resolve to {1} yet.' -f $fqdn, $TargetHost) }
Write-Output ('Result: fixed - {0} is an alias of {1}.' -f $fqdn, $TargetHost)
'@
        }
    )
}
