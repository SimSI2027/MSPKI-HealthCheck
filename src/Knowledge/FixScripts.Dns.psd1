# "Copy fix script" catalog: DNS (reverse zone, aliases). DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-05). Read with Import-PowerShellDataFile by
# src/Model/FixScripts.ps1; the product never runs a Script value (hard rule 1): it is shown and copied, and the user reviews and runs it.
# Copied from docs/REMEDIATION-PLAYBOOK.md ("Tested fix scripts", each proven in the lab by inject, fix, verify and rollback); the
# scripts are not rewritten. Generic names only. An empty field is one the playbook does not have (listed in docs/PROGRESS.md, FIX-3).
# AppliesTo: the findings the playbook entry names (status code, diagnosis topic, finding category, message); empty when that is not clear.
@{
    Entries = @(
        @{
            Id             = 'RP-02'
            Title          = 'Create the reverse lookup zone and the PTR records of the PKI hosts'
            ScriptName     = 'Fix-ReverseZone.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'NOT_CONFIGURED'; Topic = 'REVERSE_ZONE_MISSING' }
            )
            WhyItHappens   = 'the reverse zone of that subnet was never created (or was deleted); dynamic DNS can then register no PTR record.'
            WhyTheFixWorks = 'an AD-integrated reverse zone with secure updates lets each server register its own PTR at its next DNS registration; the PTR records of the PKI hosts are added now so the fix is visible at once.'
            RightsNeeded   = 'On the DNS server, elevated, DNS administrator. Example: `-Subnet24 192.0.2 -Hosts @{ 10 = ''dc01.corp.example.test''; 20 = ''sub-ca01.pki.example.test'' }`.'
            WhereToRun     = 'Run on the DNS server (a domain controller) in an elevated Windows PowerShell 5.1 window, as a DNS administrator.'
            Parameters     = @(
                @{ Name = 'Subnet24'; Required = $true; Default = ''; Description = 'e.g. 192.0.2' },
                @{ Name = 'Hosts'; Required = $true; Default = ''; Description = 'last octet => FQDN' },
                @{ Name = 'ReplicationScope'; Required = $false; Default = '''Forest'''; Description = '' }
            )
            HowToVerify    = '`Resolve-DnsName <address> -Type PTR -DnsOnly` answers the host name for each address (clear the client''s DNS cache first); product run: the five findings are gone for both accounts.'
            HowToUndo      = 'Remove-DnsServerZone -Name <zone> -Force (only for a test).'
            RiskLevel      = 'Low'
            RestartImpact  = 'No restart.'
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: the DNS server has no reverse lookup zone for the PKI servers' subnet, so no PTR record exists (scenario S-07, playbook RP-02).
Run on the DNS server (a domain controller) in an elevated Windows PowerShell 5.1 window, as a DNS administrator. Additive only.

Why the fault happens: the reverse zone of that subnet was never created (or was deleted); dynamic DNS can then register no PTR record.
Why the fix works: an AD-integrated reverse zone with secure updates lets each server register its own PTR at its next DNS
registration; the PTR records of the PKI hosts are added now so the fix is visible at once.
Undo: Remove-DnsServerZone -Name <zone> -Force (only for a test).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^\d{1,3}\.\d{1,3}\.\d{1,3}$')][string]$Subnet24,   # e.g. 192.0.2
    [Parameter(Mandatory = $true)][hashtable]$Hosts,                                                  # last octet => FQDN
    [ValidateSet('Forest', 'Domain')][string]$ReplicationScope = 'Forest'
)
$ErrorActionPreference = 'Stop'
$o = $Subnet24.Split('.')
$zone = '{0}.{1}.{2}.in-addr.arpa' -f $o[2], $o[1], $o[0]
# 1. Precheck (read-only).
$z = Get-DnsServerZone -Name $zone -ErrorAction SilentlyContinue
# 2. Backup: the list of reverse zones as they are now.
Get-DnsServerZone | Where-Object IsReverseLookupZone | Select-Object ZoneName, ZoneType, IsDsIntegrated, ReplicationScope | Format-Table -AutoSize | Out-String | Write-Output
# 3. Change: create the zone when missing; add each PTR that is missing.
if ($null -eq $z) { Add-DnsServerPrimaryZone -NetworkId ('{0}.0/24' -f $Subnet24) -ReplicationScope $ReplicationScope -DynamicUpdate Secure; Write-Output ('Created {0}' -f $zone) }
else { Write-Output ('{0} exists already' -f $zone) }
foreach ($k in $Hosts.Keys) {
    $have = Get-DnsServerResourceRecord -ZoneName $zone -Name ([string]$k) -RRType Ptr -ErrorAction SilentlyContinue
    if ($null -eq $have) { Add-DnsServerResourceRecordPtr -ZoneName $zone -Name ([string]$k) -PtrDomainName ([string]$Hosts[$k]); Write-Output ('Added PTR {0} -> {1}' -f $k, $Hosts[$k]) }
}
# 4. Verify: every address answers with its name.
foreach ($k in $Hosts.Keys) { $a = '{0}.{1}' -f $Subnet24, $k; $r = Resolve-DnsName $a -Type PTR -DnsOnly -ErrorAction SilentlyContinue; Write-Output ('{0} -> {1}' -f $a, (@($r.NameHost) -join ',')) }
'@
        },
        @{
            Id             = 'RP-03'
            Title          = 'Add the DNS alias that a certificate names'
            ScriptName     = 'Fix-MissingAlias.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'DNS_FAIL'; Topic = 'SAN_NO_DNS' }
            )
            WhyItHappens   = 'the alias was planned (put in the certificate request, or in a CA''s URL list) but its DNS record was never added, or it was deleted. Clients that use that name fail to connect although the server works.'
            WhyTheFixWorks = 'a CNAME from the alias to the host that serves it makes the name resolve; the certificate already names it.'
            RightsNeeded   = 'On the DNS server, elevated, DNS administrator. Example: `-ZoneName corp.example.test -Alias app -TargetHost web01.corp.example.test`.'
            WhereToRun     = 'Run on the DNS server (a domain controller) in an elevated Windows PowerShell 5.1 window, as a DNS administrator.'
            Parameters     = @(
                @{ Name = 'ZoneName'; Required = $true; Default = ''; Description = 'e.g. corp.example.test' },
                @{ Name = 'Alias'; Required = $true; Default = ''; Description = 'e.g. app (relative to the zone)' },
                @{ Name = 'TargetHost'; Required = $true; Default = ''; Description = 'e.g. web01.corp.example.test' }
            )
            HowToVerify    = '`Resolve-DnsName app.corp.example.test -DnsOnly` answers the alias and the host''s address; product run: the warning and the note are gone, new Pass "Every DNS name in the certificate ... resolves", for both accounts.'
            HowToUndo      = 'Remove-DnsServerResourceRecord -ZoneName <zone> -Name <alias> -RRType CName -Force (only for a test).'
            RiskLevel      = 'Low'
            RestartImpact  = 'No restart.'
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: a DNS name in a certificate (SAN) or a published address has no DNS record (scenario S-08, playbook RP-03).
Run on the DNS server (a domain controller) in an elevated Windows PowerShell 5.1 window, as a DNS administrator. Additive only.

Why the fault happens: the alias was planned (put in the certificate request, or in a CA's URL list) but its DNS record was never added,
or it was deleted. Clients that use that name fail to connect although the server works.
Why the fix works: a CNAME from the alias to the host that serves it makes the name resolve; the certificate already names it.
Undo: Remove-DnsServerResourceRecord -ZoneName <zone> -Name <alias> -RRType CName -Force (only for a test).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ZoneName,     # e.g. corp.example.test
    [Parameter(Mandatory = $true)][string]$Alias,        # e.g. app (relative to the zone)
    [Parameter(Mandatory = $true)][string]$TargetHost    # e.g. web01.corp.example.test
)
$ErrorActionPreference = 'Stop'
# 1. Precheck (read-only): no record of any type with that name; the target resolves.
$have = Get-DnsServerResourceRecord -ZoneName $ZoneName -Name $Alias -ErrorAction SilentlyContinue
if ($null -ne $have) { Write-Output ('{0}.{1} already has a record ({2}): nothing to do.' -f $Alias, $ZoneName, (@($have.RecordType) -join ',')); return }
if ($null -eq (Resolve-DnsName $TargetHost -DnsOnly -ErrorAction SilentlyContinue)) { throw ('The target {0} does not resolve: stopping.' -f $TargetHost) }
# 2. Backup: nothing to save (the name has no record); the state is written to the output.
Write-Output ('Before: no record named {0} in {1}' -f $Alias, $ZoneName)
# 3. Change.
Add-DnsServerResourceRecordCName -ZoneName $ZoneName -Name $Alias -HostNameAlias $TargetHost
# 4. Verify.
$r = Resolve-DnsName ('{0}.{1}' -f $Alias, $ZoneName) -DnsOnly
Write-Output (@($r | ForEach-Object { '{0} {1} {2}{3}' -f $_.Name, $_.Type, $_.NameHost, $_.IPAddress }) -join ' | ')
'@
        }
    )
}
