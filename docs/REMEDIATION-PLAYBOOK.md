# Remediation playbook

What is known to repair a fault, written so that a person can do it by hand and so that a Fix button (`docs/FIX-MODE.md`) does exactly
the same. Names are the generic ones of `docs/NAMING.md`.

## Rules

1. **A fix is listed under "Proven fixes" only after it has been run in the lab**, in a batch the owner approved (`docs/SCENARIOS.md`):
   inject, detect, fix, verify, roll back, restore check. Each with its date. A fix that was only read about, reasoned out or run
   half-way is a candidate, never proven. A repair whose fix and verify ran in the lab but whose rollback did not is listed in its own
   section with exactly that status.
2. A Fix button may exist only for a proven fix (REQUIREMENTS FX-20e, FX-72). The manual steps here and the button do the same thing.
3. Every step is marked **check** (read-only) or **change**. A "how to confirm" step is never a change.
4. No step handles a key or a password. Steps that need a new certificate are for the PKI owner and say so.
5. An entry that stops being true (a Windows change, a lab result) is corrected or moved back to candidates, with the date and why.

## Entry format

Each entry under "Tested fix scripts" is generated from the product's catalog, in this order:

```
### <Fix id>: <Title> (<script file name>)
- Offered by the product:  yes, or no with the reason (under revision, withdrawn)
- Repairs (cause):         the one cause this script repairs; class Repair or Removal
- Applies to:              the status codes and topics of the findings the entry is about
- Where to run / Rights needed
- Why it happens / Why the fix works
- Safety:                  what the script refuses to touch
- Parameters
- How to verify / How to undo
- Risk / Restart impact
- Proven in lab:           the dates of inject, detect, fix, verify and undo; earlier sessions below
  (then the script itself)
```

How to confirm a cause by hand is not part of these entries: the finding's own walkthrough in the product lists the read-only checks
for it, and `docs/SCENARIOS.md` records how each fault was set up in the lab.

## Proven fixes

The catalog holds 44 entries (RP-01 to RP-45; RP-27 was disproven and is not in it): **29 Offerable, 14 Under revision, 1 Withdrawn** (since LAB-7, 2026-12-23).
Only an Offerable entry is ever offered, and only on a finding whose run confirmed the cause it repairs (`docs/FIX-MODE.md` section 12).
Every entry has been run in the lab at some point; the state says whether the product offers it today. RP-01b (below, under History) is not
proven and is not in the catalog.

## Index: from a finding to its entry

Find the finding's topic or status code, then read the entry under "Tested fix scripts". The last column says in one line how the fault
is put there **in an isolated lab, for learning only; never do it on a production PKI**.

| Entry | State | Findings it is about | How the lab puts the fault there |
|---|---|---|---|
| RP-01 | Offerable | `CA_SERVICE_STOPPED` | Stop Certificate Services on the CA host. |
| RP-02 | Under revision | `REVERSE_ZONE_MISSING` | Remove the reverse lookup zone of the server subnet. |
| RP-03 | Offerable | `SAN_NO_DNS`, `DNS_NO_ANSWER` | Remove the DNS alias that a published address uses. |
| RP-04 | Offerable | `NTAUTH_AIA_MISMATCH` | Publish the certificate of an earlier CA installation into NTAuth. |
| RP-05 | Under revision | `RPC_ACCESS_DENIED` | Remove the group's entries from the machine-wide DCOM limits of the CA host. |
| RP-06 | Under revision | `CA_AUDIT_OFF` | Turn CA auditing off. |
| RP-07 | Offerable | `ESC6` | Set the "SAN from request attributes" policy flag on the CA. |
| RP-08 | Offerable | `ESC11` | Clear "enforce encryption for requests" on the CA. |
| RP-09 | Offerable | `ESC7` | Give an empty test group "Manage CA". |
| RP-10 | Offerable | `NTAUTH_MISSING` | Remove the current CA certificate from NTAuth (value saved first). |
| RP-11 | Offerable | `AD_CA_CERT_NOT_PUBLISHED`, `CONFIG_MISMATCH` | Remove the current CA certificate from the CA's AIA object (value saved first). |
| RP-12 | Offerable | `TEMPLATE_OBJECT_MISSING` | Add a template name with no template object to the CA's list. |
| RP-13 | Offerable | `CRL_STALE` | Write a saved older delta CRL back into Active Directory. |
| RP-14 | Under revision | `ESC1`, `ESC2`, `ESC3`, `ESC4`, `ESC9`, `ESC13`, `ESC15` | Create a new test template with the risky settings and a broad right. |
| RP-15 | Under revision | `SERVICE_FAILING`, `NDES_UNREACHABLE` | Stop the SCEP application pool on the NDES host. |
| RP-16 | Offerable | `ESC8` | Turn Require SSL and Extended Protection off for Web Enrollment. |
| RP-17 | Offerable | `NDES_RA_TEMPLATE_UNPUBLISHED`, `NDES_TEMPLATE_UNPUBLISHED` | Remove a template the service uses from its CA's list. |
| RP-18 | Offerable | `OCSP_ERROR_STATUS` | Stop the Online Responder service. |
| RP-19 | Offerable | `OCSP_UNAVAILABLE` | Stop the Online Responder's application pool. |
| RP-20 | Offerable | `HTTP_NOT_FOUND` | Move the CRL file out of the web folder. |
| RP-21 | Offerable | `HTTP_CONTENT_LABEL` | Serve the CRL and certificate files as text/plain. |
| RP-22 | Offerable | `HTTP_404` | Turn double escaping off on the publication folder. |
| RP-23 | Under revision | `CRL_STALE` | Remove the CA computer account's write right on the publication share. |
| RP-24 | Offerable | `TCP_FAIL`, `TIMEOUT` | Stop the web site that serves the publication folder. |
| RP-25 | Under revision | `OCSP_REVOKED_ANSWERED_GOOD` | Ask the responder about a test certificate, then revoke it and publish the CRL. |
| RP-26 | Offerable | `ESC16` | Add the SID security extension to the CA's disabled extensions. |
| RP-28 | Offerable | `CES_CEP_ENDPOINT_FAIL` | Stop the application pool of the enrollment web service. |
| RP-29 | Under revision | `CES_SPN_MISSING` | Remove the HTTP service name from the web service account. |
| RP-30 | Under revision | `CES_DELEGATION_MISSING` | Remove constrained delegation from the web service account. |
| RP-31 | Under revision | `CES_ACCOUNT_DISABLED` | Disable the web service account. |
| RP-32 | Under revision | `TLS_NAME_MISMATCH`, `TLS_HANDSHAKE_FAIL` | Bind a certificate that does not name the address in use. |
| RP-33 | Withdrawn | `DNS_NO_ANSWER` | Publish a test CES address on a host that does not exist. |
| RP-34 | Offerable | `ESC8` | Allow plain HTTP and turn Extended Protection off on the web service. |
| RP-35 | Offerable | `LOCAL_CERT_TEMPLATE_UNPUBLISHED` | Remove from the CA's list a template that a certificate in use came from. |
| RP-36 | Offerable | `CA_KBR_FLAG_MISSING` | Remove the CA's renew-on-behalf-of flag. |
| RP-37 | Offerable | `STALE_CA_OBJECT` | Create test directory objects for a CA that never existed. |
| RP-38 | Offerable | `CA_LEFTOVER_AIA` | Create test directory objects for a CA that never existed. |
| RP-39 | Offerable | `CA_LEFTOVER_CDP` | Create test directory objects for a CA that never existed. |
| RP-40 | Offerable | `CA_LEFTOVER_KRA` | Create test directory objects for a CA that never existed. |
| RP-41 | Offerable | `CA_LEFTOVER_NTAUTH` | Put the certificate of a test CA that does not exist into NTAuth. |
| RP-42 | Offerable | `CA_NOT_CERT_PUBLISHER` | Remove the CA's computer account from Cert Publishers of the other domain. |
| RP-43 | Under revision | `NETWORK_TIMEOUT` | Add a firewall block rule on the CA host for one other computer. |
| RP-44 | Under revision | `DNS_NO_ANSWER` | Add a local name-resolution rule that sends a PKI name elsewhere. |
| RP-45 | Under revision | no finding yet | Set a manual time source on a domain member. |

## Tested fix scripts ("Copy fix script", REQUIREMENTS FS-01 to FS-06)

Entries added or changed after FIX-4 carry their own, later proof dates.

**FIX-4 (2026-11-30 to 2026-12-01, owner-approved unattended session).** Every script below was rewritten so that a stranger can run it against a
production PKI: a header that says where to run it, why the fault happens, why the fix works, what it refuses (Safety) and how to undo it;
one comment per parameter; four numbered steps (1. Precheck, read-only, stops with "Result: nothing to do" when the fault is absent;
2. Backup; 3. Change; 4. Verify) and a plain "Result: fixed" or "Result: not fixed" line. Each was then proven again in the lab with
exactly this text (lab names passed as parameters at run time; none is in the text): fault injected, detected by the product as
CORP\std-user and as CORP\pki-admin, fixed by the script, verified on the server and by a product run, undone (as "How to undo"
says), fixed again, and a final run compared with the baseline. Where a script refuses something that would harm a healthy system,
that refusal was run in the lab too (for example RP-09 with the Domain Admins SID, RP-04 with the current CA certificate, RP-14 on a
template meant for everybody). The block above each script is generated from the product catalog (src/Knowledge/FixScripts.*.psd1),
so the playbook and the product say the same; the recorded findings that map each entry are in tests/fixtures/fix-findings.json.

### RP-01: Start Certificate Services on a CA host (`Fix-CaServiceStopped.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ca-service-stopped`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-service-stopped`; class Repair
- Applies to:        `SERVICE_STOPPED`, topic `CA_SERVICE_STOPPED`.
- Where to run:      On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the CA host.
- Why it happens:    The CA service (CertSvc) is not running. It stopped by hand, crashed, or failed at boot (for example with 0x80092013 when the revocation of its own CA certificate could not be checked because the directory was not ready). Service recovery actions do not cover a failed start, so it stays stopped. While it is down the CA issues nothing and publishes no CRL.
- Why the fix works: Starting the service needs no configuration change; at start the CA publishes any overdue CRL by itself.
- Safety:            The script changes nothing when the service runs, and it refuses a service that is DISABLED (that is usually on purpose: a retired CA must not come back by mistake). A service that is still starting or stopping gets 60 seconds to settle; otherwise nothing is changed. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-01-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the record of the service state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It waits until CertSvc runs and certutil -ping answers (each up to 60 seconds). Then run the health check: the Fail "Certificate Services on the CA host ... is not running" is gone and the CA is read again (in the lab the run equalled the healthy baseline).
- How to undo:       Stop-Service CertSvc on the CA host (puts back the stopped state; only for a test).
- Risk:              Low: it starts a service that is set to start automatically and changes no setting; a disabled service is refused.
- Restart impact:    None: the service was not running; starting it took about 3 seconds in the lab and the CA answered at once.
- Proven in lab (FIX-11): inject 2026-12-07 · detect 2026-12-07 (Fail `SERVICE_STOPPED`, Confirmed with the cause (administrator and normal user)) · fix 2026-12-07 · verify 2026-12-07 · undo 2026-12-07 (Stop-Service CertSvc (the HowToUndo, the same action as the inject), then the script again (exit code 0); a second run said nothing to do (exit 0); the service caught while stopping: the script waited, then fixed it; the CA answered the second certutil -ping (F11-1); backup folders under %ProgramData% for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (Stop-Service CertSvc (the same action as the inject), then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (Stop-Service CertSvc (the same action as the inject), then the script again)
  - Proven in lab (NIGHT-1): inject 2026-11-30 (service stopped) · detect 2026-11-30 (`SERVICE_STOPPED`, Fail, Confirmed, both accounts) · fix 2026-11-30 · verify 2026-11-30 (both runs equal the baseline) · rollback = the inject · `sub-ca01`
  - FIX-2 (2026-11-30, re-inject): first cause is now "stopped for maintenance and not started again" (Most common): the run links the root CA's CRL, current, so "stopped itself at start-up" steps down (N1-05 fixed). Fixed by this script.

```powershell
<#
Fix: Certificate Services (CertSvc) is stopped on a CA host (fix script RP-01).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-CaServiceStopped.ps1

Why the fault happens: the CA service (CertSvc) is not running. It stopped by hand, crashed, or failed at boot (for example with
0x80092013 when the revocation of its own CA certificate could not be checked because the directory was not ready). Service recovery
actions do not cover a failed start, so it stays stopped. While it is down the CA issues nothing and publishes no CRL.
Why the fix works: starting the service needs no configuration change; at start the CA publishes any overdue CRL by itself.
Safety: the script changes nothing when the service runs, and it refuses a service that is DISABLED (that is usually on purpose: a
retired CA must not come back by mistake). A service that is still starting or stopping is given 60 seconds to settle; if it does
not, nothing is changed. After the start the script waits up to 60 seconds for Running, then up to 60 seconds for the CA to answer.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in
the backup folder the script printed).
Undo: Stop-Service CertSvc (puts back the stopped state; only for a test).
#>
[CmdletBinding()]
param(
    # Folder for the record of the service state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-01-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line and ends the script with its exit code; an unexpected error is reported the same way.
$changed = $false
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
function Get-SvcState { try { return [string](Get-Service -Name CertSvc).Status } catch { return 'Unknown' } }
# Reads the state every 2 seconds, for up to 60 seconds, until it is one of the wanted ones; returns the last state read.
function Wait-SvcState([string[]]$Wanted) {
    $now = Get-SvcState
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-SvcState }
    return $now
}
# 1. Precheck (read-only): this is a CA host, the service has settled and is stopped, and it is not disabled on purpose.
if ($null -eq (Get-Service -Name CertSvc -ErrorAction SilentlyContinue)) { Exit-Result 1 'Result: not fixed - this computer has no Certificate Services (CertSvc). Run the script on the CA host named in the finding. Nothing was changed.' }
$state = Wait-SvcState @('Running', 'Stopped')
if ($state -eq 'Running') { Exit-Result 0 'Result: nothing to do - CertSvc is already running.' }
if ($state -ne 'Stopped') { Exit-Result 1 ('Result: not fixed - CertSvc was still not Running or Stopped after 60 seconds (state: {0}), so nothing was changed: run the script again once it has settled.' -f $state) }
$mode = (Get-CimInstance -ClassName Win32_Service -Filter "Name='CertSvc'").StartMode
if ($mode -eq 'Disabled') { Exit-Result 1 'Result: not fixed - CertSvc is DISABLED, which is usually on purpose (a retired or replaced CA). Nothing was changed; enable it yourself only if this CA must run.' }
Write-Output ('Before: CertSvc {0}, start mode {1}' -f $state, $mode)
# 2. Backup (a record of the service state and settings; nothing in them is changed).
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
sc.exe query CertSvc | Out-File (Join-Path $BackupPath 'certsvc-query.txt')
sc.exe qc CertSvc | Out-File (Join-Path $BackupPath 'certsvc-config.txt')
sc.exe qfailure CertSvc | Out-File (Join-Path $BackupPath 'certsvc-failure.txt')
if (-not (Test-Path (Join-Path $BackupPath 'certsvc-config.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change: start the service. The start returns at once (Start-Service would wait without a time limit); a start that Windows refuses
# is not shown as an error: the state read below says what happened.
$changed = $true
try { (Get-Service -Name CertSvc).Start() } catch { Write-Output 'Windows did not accept the start of CertSvc.' }
# 4. Verify: running, and the CA answers on its request interface. The CA answers a second or two after the service reports Running,
# so it is asked every 2 seconds, for up to 60 seconds.
$state = Wait-SvcState @('Running')
if ($state -ne 'Running') { Exit-Result 2 ('Result: stopped partway - after waiting 60 seconds CertSvc is {0}, not Running. See the Application log (source CertificationAuthority) for the reason; the state before the change is in {1}.' -f $state, $BackupPath) }
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$alive = $false
for ($i = 0; $i -lt 30 -and -not $alive; $i++) {
    if ($i -gt 0) { Start-Sleep -Seconds 2 }
    $ping = certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $ca) -ping 2>&1
    $alive = ($LASTEXITCODE -eq 0)
}
Write-Output ('After: CertSvc {0}; the CA answers certutil -ping: {1}' -f $state, $alive)
if (-not $alive) { Exit-Result 2 ('Result: stopped partway - CertSvc runs but the CA does not answer ({0}); see the Application log (source CertificationAuthority). The state before the change is in {1}.' -f (@($ping) -join ' | '), $BackupPath) }
Exit-Result 0 'Result: fixed - Certificate Services runs and the CA answers.'
```

### RP-02: Create the reverse lookup zone of the PKI hosts' subnet and their PTR records (`Fix-ReverseZone.ps1`)
- Offered by the product: no, under revision: FIX-8 (owner decisions D32 and D33): the script text changed (the backup goes to %ProgramData%\MSPKI-HealthCheck\Backups under a folder for Administrators and SYSTEM only, parameter -BackupPath); offerable again only after a passed live cycle of this build in FIX-8. NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `reverse-zone-missing`; class Repair
- Applies to:        `NOT_CONFIGURED`, topic `REVERSE_ZONE_MISSING`.
- Where to run:      On the DNS server that holds the forest's zones (a domain controller), in an elevated Windows PowerShell 5.1 window.
- Rights needed:     DNS administrator (DnsAdmins or Domain Admins) on that DNS server.
- Why it happens:    The reverse zone of that subnet was never created (or was deleted); dynamic DNS can then register no PTR record.
- Why the fix works: An AD-integrated reverse zone with secure updates lets each server register its own PTR at its next DNS registration; the PTR records of the PKI hosts are added now so the fix is visible at once.
- Safety:            The script stops without a change when a reverse zone that covers the subnet already exists on this server (/24, /16 or /8), when another DNS server already answers for the subnet's addresses, or when a host name does not resolve to the address it is given. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-Subnet24` (required): The first three octets of the subnet, for example 192.0.2 (the zone 2.0.192.in-addr.arpa is created). · `-Hosts` (required): The PKI hosts to add a PTR record for: last octet => full DNS name, for example @{ 20 = 'sub-ca01.corp.example.test' }. · `-ReplicationScope` (optional; default `'Forest'`): Where AD replicates the new zone: Forest (every DNS server of the forest) or Domain (the DNS servers of this domain). · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-02-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the record of the reverse zones before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that every address answers with its host name. Then run the health check: the Information "hold no reverse lookup zone for the subnet" is gone (in the lab the run equalled the baseline).
- How to undo:       Remove-DnsServerZone -Name <the zone the script printed> -Force (only for a test).
- Risk:              Low: it only adds a zone and PTR records, and refuses when a reverse zone that covers the subnet exists here, another DNS server already answers for the addresses, or a host name does not resolve to its address.
- Restart impact:    None: no service restarts; the zone answers within seconds (1.4 seconds in the lab).
- Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (the zone removed again (the same action as the inject), then the script again)
- Earlier sessions:
  - Proven in lab (NIGHT-1): inject 2026-11-30 (zone deleted after an export) · detect 2026-11-30 (one `NOT_CONFIGURED` finding for the subnet, SOA evidence) · fix · verify · rollback = the inject · `dc01`

```powershell
<#
Fix: the DNS server has no reverse lookup zone for the PKI servers' subnet, so no PTR record exists (fix script RP-02).
Run ON THE DNS SERVER (a domain controller) in an elevated Windows PowerShell 5.1 window, as a DNS administrator. Additive only.
Example: .\Fix-ReverseZone.ps1 -Subnet24 192.0.2 -Hosts @{ 10 = 'dc01.corp.example.test'; 20 = 'sub-ca01.corp.example.test' }

Why the fault happens: the reverse zone of that subnet was never created (or was deleted); dynamic DNS can then register no PTR record.
Why the fix works: an AD-integrated reverse zone with secure updates lets each server register its own PTR at its next DNS
registration; the PTR records of the PKI hosts are added now so the fix is visible at once.
Safety: the script stops without a change when a reverse zone that covers the subnet already exists on this server (/24, /16 or /8),
when another DNS server already answers for the subnet's addresses, or when a host name does not resolve to the address it is given.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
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
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
Import-Module DnsServer
$o = $Subnet24.Split('.')
$zone = '{0}.{1}.{2}.in-addr.arpa' -f $o[2], $o[1], $o[0]
$covering = @($zone, ('{0}.{1}.in-addr.arpa' -f $o[1], $o[0]), ('{0}.in-addr.arpa' -f $o[0]))
# 1. Precheck (read-only).
$have = @(Get-DnsServerZone | Where-Object { $covering -contains $_.ZoneName })
if ($have.Count -gt 0) { Exit-Result 0 ('Result: nothing to do - this DNS server already has the reverse zone {0}. A missing PTR record in an existing zone is a different finding.' -f (($have | ForEach-Object ZoneName) -join ', ')) }
foreach ($k in $Hosts.Keys) {
    $ip = '{0}.{1}' -f $Subnet24, $k
    $a = @(Resolve-DnsName -Name ([string]$Hosts[$k]) -Type A -DnsOnly -ErrorAction SilentlyContinue | Where-Object { $_.Type -eq 'A' } | ForEach-Object IPAddress)
    if ($a -notcontains $ip) { Exit-Result 1 ('Result: not fixed - {0} does not resolve to {1} (it resolves to: {2}). Check the -Hosts list; nothing was changed.' -f $Hosts[$k], $ip, $(if ($a) { $a -join ', ' } else { 'nothing' })) }
    $p = Resolve-DnsName -Name $ip -Type PTR -DnsOnly -ErrorAction SilentlyContinue | Where-Object { $_.Type -eq 'PTR' }
    if ($p) { Exit-Result 1 ('Result: not fixed - {0} already has a PTR record ({1}) from another DNS server: the reverse zone lives elsewhere. Nothing was changed.' -f $ip, (@($p.NameHost) -join ', ')) }
}
Write-Output ('Before: no reverse zone for {0}.0/24 on this server; {1} host(s) to add' -f $Subnet24, $Hosts.Count)
# 2. Backup (the list of reverse zones as they are now; the change only adds).
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Get-DnsServerZone | Where-Object IsReverseLookupZone | Select-Object ZoneName, ZoneType, IsDsIntegrated, ReplicationScope | Export-Clixml (Join-Path $BackupPath 'reverse-zones-before.xml')
if (-not (Test-Path (Join-Path $BackupPath 'reverse-zones-before.xml'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change: create the zone, then one PTR per host.
$changed = $true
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
if ($bad -gt 0) { Exit-Result 2 ('Result: stopped partway - the zone is created, but {0} address(es) do not answer with their name yet: wait for the zone to load, then run the script again. The state before the change is in {1}.' -f $bad, $BackupPath) }
Exit-Result 0 ('Result: fixed - the reverse zone {0} exists and every host has its PTR record.' -f $zone)
```

### RP-03: Add the DNS alias that a certificate or a published address names (`Fix-MissingAlias.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`dns-alias-missing`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `dns-alias-missing`; class Repair
- Applies to:        `DNS_FAIL`, topic `SAN_NO_DNS`; or `DNS_FAIL`, category `CDP`, topic `DNS_NO_ANSWER`; or `DNS_FAIL`, category `AIA`, topic `DNS_NO_ANSWER`.
- Where to run:      On the DNS server that holds the zone (a domain controller), in an elevated Windows PowerShell 5.1 window.
- Rights needed:     DNS administrator (DnsAdmins or Domain Admins) on that DNS server.
- Why it happens:    The alias was planned (put in the certificate request, or in a CA's URL list) but its DNS record was never added, or it was deleted. Clients that use that name fail to connect although the server works.
- Why the fix works: A CNAME from the alias to the host that serves it makes the name resolve; the certificate already names it.
- Safety:            The script stops without a change when the name already has a record or already resolves, when no zone on that server holds the name, when a short name comes without -ZoneName, or when the target does not resolve. It never doubles the zone, and it says fixed only after that DNS server answers for the full name with the alias and an address of the target.
- Parameters:        `-Alias` (required; filled from the finding): The name from the finding: the full name of the address (for example pki.corp.example.test), or its first label with -ZoneName. · `-TargetHost` (required): The full name of the host that really serves the alias, for example web01.corp.example.test. · `-ZoneName` (optional): The DNS zone that holds the alias. Without it, the script takes the longest zone on that DNS server that the full name lies in, and says which. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-03-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the alias resolves to the target. Then run the health check: the Warning "names ... in its Subject Alternative Name, but ... does not resolve" is gone (in the lab the run equalled the baseline). Clients that cached the failed lookup may need ipconfig /flushdns.
- How to undo:       Run the line the script printed after "Undo:": Remove-DnsServerResourceRecord for the one alias it added.
- Risk:              Low: it adds one CNAME for a name that has no record and does not resolve; it refuses when no zone on that server holds the name or the target does not resolve.
- Restart impact:    None: no service restarts.
- Proven in lab (FIX-12): inject 2026-12-08 · detect 2026-12-08 (Fail `DNS_FAIL` on the CRL address, cause `dns-alias-missing` confirmed by the forest's DNS servers asked directly; -Alias filled from the finding (administrator and normal user)) · fix 2026-12-08 · verify 2026-12-08 · undo 2026-12-08 (the printed undo line run (the alias removed again, the same action as the inject), then the script again with the full name and -ZoneName (no doubled zone); a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the HowToUndo (the CNAME removed again: the inject), then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (the record removed again (the same action as the inject), then the script again)
  - Proven in lab (NIGHT-1): inject 2026-11-30 (CNAME deleted) · detect 2026-11-30 (`DNS_FAIL`, Warning, Confirmed) · fix · verify · rollback = the inject · `dc01`

```powershell
<#
Fix: a DNS name in a certificate (SAN) or a published address has no DNS record (fix script RP-03).
Run ON THE DNS SERVER (a domain controller) in an elevated Windows PowerShell 5.1 window, as a DNS administrator. Additive only.
Example: .\Fix-MissingAlias.ps1 -Alias pki.corp.example.test -TargetHost web01.corp.example.test
     or: .\Fix-MissingAlias.ps1 -Alias pki -ZoneName corp.example.test -TargetHost web01.corp.example.test

Why the fault happens: the alias was planned (put in the certificate request, or in a CA's URL list) but its DNS record was never added,
or it was deleted. Clients that use that name fail to connect although the server works.
Why the fix works: a CNAME from the alias to the host that serves it makes the name resolve; the certificate already names it.
Safety: the script stops without a change when the name already has a record or already resolves, when no zone on this server holds
the name, when a short name comes without -ZoneName, or when the target does not resolve. It says "fixed" only after this DNS server
answers for the full name with the alias and an address of the target.
Exit codes: 0 fixed or nothing to do; 1 not fixed, nothing changed; 2 stopped partway (the printed undo line removes the record).
Undo: the script prints the exact command at the end ("Undo: ..."): it removes the alias it added.
#>
[CmdletBinding()]
param(
    # The name from the finding: the full name (pki.corp.example.test) or, with -ZoneName, its first label (pki).
    [Parameter(Mandatory = $true)][string]$Alias,
    # The full name of the host that really serves the alias, for example web01.corp.example.test.
    [Parameter(Mandatory = $true)][string]$TargetHost,
    # The DNS zone that holds the alias, for example corp.example.test. Without it: the longest zone on this DNS server that the full name lies in.
    [string]$ZoneName = '',
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-03-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line and ends the script with its exit code; an unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0}' -f $_.Exception.Message); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
Import-Module DnsServer
# What this DNS server itself answers for a name (asked directly, so no cached answer of this computer counts).
function Get-LocalAnswer([string]$Name) { @(Resolve-DnsName -Name $Name -Server 127.0.0.1 -DnsOnly -ErrorAction SilentlyContinue) }
# 1. Precheck (read-only): the name and its zone, no record and no answer for it, the target resolves.
$name = $Alias.Trim().TrimEnd('.').ToLowerInvariant()
$zone = $ZoneName.Trim().TrimEnd('.').ToLowerInvariant()
if (-not $name) { Exit-Result 1 'Result: not fixed - -Alias is empty. Nothing was changed.' }
if ($zone) {
    if ($null -eq (Get-DnsServerZone -Name $zone -ErrorAction SilentlyContinue)) { Exit-Result 1 ('Result: not fixed - the zone {0} is not on this DNS server: run the script on a DNS server that holds it. Nothing was changed.' -f $zone) }
    if ($name -eq $zone) { Exit-Result 1 ('Result: not fixed - {0} is the zone itself, not a name in it. Nothing was changed.' -f $name) }
    if ($name.EndsWith('.' + $zone)) { $rel = $name.Substring(0, $name.Length - $zone.Length - 1) }
    elseif ($name.Contains('.')) { Exit-Result 1 ('Result: not fixed - {0} is not a name in the zone {1}: give the full name from the finding, or its first label with the zone that holds it. Nothing was changed.' -f $name, $zone) }
    else { $rel = $name }
}
else {
    if (-not $name.Contains('.')) { Exit-Result 1 ('Result: not fixed - {0} is a short name: give the full name from the finding, or add -ZoneName. Nothing was changed.' -f $name) }
    $zone = @(Get-DnsServerZone -ErrorAction SilentlyContinue | Where-Object { -not $_.IsReverseLookupZone } | ForEach-Object { ([string]$_.ZoneName).ToLowerInvariant() } |
            Where-Object { $name.EndsWith('.' + $_) } | Sort-Object -Property Length -Descending | Select-Object -First 1)
    if ($zone.Count -eq 0) { Exit-Result 1 ('Result: not fixed - no zone on this DNS server holds {0}: run the script on a DNS server that holds its zone. Nothing was changed.' -f $name) }
    $zone = [string]$zone[0]
    $rel = $name.Substring(0, $name.Length - $zone.Length - 1)
}
$fqdn = '{0}.{1}' -f $rel, $zone
$target = $TargetHost.Trim().TrimEnd('.').ToLowerInvariant()
$have = Get-DnsServerResourceRecord -ZoneName $zone -Name $rel -ErrorAction SilentlyContinue
if ($null -ne $have) { Exit-Result 0 ('Result: nothing to do - {0} already has a record in the zone {1} ({2}).' -f $fqdn, $zone, (@($have.RecordType) -join ',')) }
if (@(Get-LocalAnswer $fqdn | Where-Object { $_.Type -in 'A', 'AAAA', 'CNAME' }).Count -gt 0) { Exit-Result 0 ('Result: nothing to do - {0} already resolves on this DNS server (from a delegation or another zone).' -f $fqdn) }
if (@(Get-LocalAnswer $target | Where-Object { $_.Type -in 'A', 'AAAA' }).Count -eq 0) { Exit-Result 1 ('Result: not fixed - the target {0} does not resolve on this DNS server. Nothing was changed.' -f $target) }
Write-Output ('Before: no record named {0} in the zone {1}; the target {2} resolves' -f $rel, $zone, $target)
# 2. Backup (the name has no record, so nothing can be overwritten; the state is written down).
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
('{0}: no record before the change (zone {1}, name {2})' -f $fqdn, $zone, $rel) | Out-File (Join-Path $BackupPath 'alias-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'alias-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change.
$undo = 'Undo: Remove-DnsServerResourceRecord -ZoneName {0} -Name {1} -RRType CName -Force' -f $zone, $rel
$changed = $true
Add-DnsServerResourceRecordCName -ZoneName $zone -Name $rel -HostNameAlias $target
# 4. Verify: this DNS server answers for the full name with the alias and an address of the target (read every 2 seconds, up to 20 seconds).
$ok = $false
for ($i = 0; $i -lt 10 -and -not $ok; $i++) {
    if ($i -gt 0) { Start-Sleep -Seconds 2 }
    $r = Get-LocalAnswer $fqdn
    $ok = (@($r | Where-Object { $_.Type -eq 'CNAME' -and ([string]$_.NameHost).TrimEnd('.').ToLowerInvariant() -eq $target }).Count -gt 0 -and @($r | Where-Object { $_.Type -in 'A', 'AAAA' }).Count -gt 0)
}
Write-Output ('After: {0}' -f $(if (@($r).Count) { (@($r | ForEach-Object { '{0} {1} {2}{3}' -f $_.Name, $_.Type, $_.NameHost, $_.IPAddress }) -join ' | ') } else { 'no answer' }))
if (-not $ok) { Exit-Result 2 ('Result: stopped partway - the alias was added, but after 20 seconds this DNS server does not answer for {0} with {1} and its address. Check the record in the zone {2}; the undo line below removes it.' -f $fqdn, $target, $zone) }
Exit-Result 0 ('Result: fixed - {0} is an alias of {1} and resolves on this DNS server.' -f $fqdn, $target)
```

### RP-04: Remove a leftover CA certificate of an earlier installation from NTAuth (`Fix-NtAuthLeftover.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ca-installation-retired`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-installation-retired`; class Removal
- Applies to:        `CONFIG_MISMATCH`, topic `NTAUTH_AIA_MISMATCH`, message like "* is in NTAuth but not in the AIA container: a leftover of an earlier installation*".
- Where to run:      On any domain-joined computer, in Windows PowerShell 5.1.
- Rights needed:     Enterprise Admins (write on CN=NTAuthCertificates in the Configuration partition).
- Why it happens:    A CA was reinstalled with a new key; AIA was cleaned, NTAuth was not. The old certificate stays trusted for sign-in with certificates (smart card, PKINIT, client authentication) although no CA signs with that key any more.
- Why the fix works: Removing only that one value leaves every current CA certificate in NTAuth; computers drop it at their next policy refresh.
- Safety:            The script removes the value only when it is a leftover: it has the same CA name as an Enterprise CA of this forest, no Enterprise CA object carries it, and no AIA object holds it (an older generation that still signs valid certificates stays in AIA and must stay in NTAuth). A third-party or standalone CA that was put into NTAuth on purpose is never touched. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-Thumbprint` (required): Thumbprint (SHA-1, 40 hex characters) of the leftover certificate, from the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-04-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of every NTAuth value as a .cer file (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads NTAuthCertificates: the value is gone and every other value is still there. Then run the health check: the Warning "... is in NTAuth but not in the AIA container: a leftover of an earlier installation" is gone; a computer that still holds it locally drops it at its next policy refresh (certutil -pulse to hurry; in the lab the run then equalled the baseline).
- How to undo:       Run the line the script printed after "Undo:": certutil -dspublish -f <backup folder>\ntauth-<thumbprint>.cer NTAuthCA (only for a test).
- Risk:              High: it removes a CA certificate from forest-wide sign-in trust; if certificates of that old key were still used to sign in, those sign-ins would fail. The script removes it only when it has the name of an Enterprise CA of this forest and no Enterprise CA object and no AIA object carries it.
- Restart impact:    None: no service restarts; computers drop the value at their next policy refresh (about 8 hours, or certutil -pulse).
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Warning CONFIG_MISMATCH with the confirmed cause, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (the leftover put back from its saved copy; both accounts Warning CONFIG_MISMATCH with the cause, old and new build; refused with exit code 1 and nothing changed: a current CA certificate; fixed (exit 0), the health check then equal to the baseline; the printed undo line run (the leftover back), then the script again (exit 0); a second run said nothing to do (exit 0); NTAuth ordered and sorted hashes equal to before; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (certutil -dspublish -f of the saved .cer from the backup folder (the HowToUndo): the leftover was back; then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (certutil -dspublish -f of the saved .cer from the script backup: the leftover is back)
  - Proven in lab (NIGHT-1): inject 2026-11-30 (saved leftover published again) · detect 2026-11-30 (one `CONFIG_MISMATCH` finding, Confirmed, first cause right) · fix · verify · rollback = the inject · forest NTAuth object. The first run of the script stopped on a script bug before any change (the configuration partition name was read as a collection); fixed, then run

```powershell
<#
Fix: NTAuthCertificates holds a CA certificate of an earlier installation that no CA uses any more (fix script RP-04).
Run on a domain-joined computer as an Enterprise Admin, in Windows PowerShell 5.1. Changes one forest-wide AD object.
Example: .\Fix-NtAuthLeftover.ps1 -Thumbprint 0123456789ABCDEF0123456789ABCDEF01234567

Why the fault happens: a CA was reinstalled with a new key; AIA was cleaned, NTAuth was not. The old certificate stays trusted for
sign-in with certificates (smart card, PKINIT, client authentication) although no CA signs with that key any more.
Why the fix works: removing only that one value leaves every current CA certificate in NTAuth; computers drop it at their next policy
refresh.
Safety: the script removes the value only when it is a leftover: it has the same CA name as an Enterprise CA of this forest, no
Enterprise CA object carries it, and no AIA object holds it (an older generation that still signs valid certificates stays in AIA
and must stay in NTAuth). A third-party or standalone CA that was put into NTAuth on purpose is never touched.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (every NTAuth value before the change is
in the backup folder the script printed, and the printed undo line puts the removed value back).
Undo: the script prints the exact command at the end ("Undo: ..."): certutil -dspublish -f <the saved .cer file in the backup folder> NTAuthCA
#>
[CmdletBinding()]
param(
    # Thumbprint (SHA-1, 40 hex characters) of the leftover certificate, from the finding.
    [Parameter(Mandatory = $true)][ValidatePattern('^[0-9A-Fa-f]{40}$')][string]$Thumbprint,
    # Folder for the backup of every NTAuth value as a .cer file (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-04-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$tp = $Thumbprint.ToUpperInvariant()
function Get-Cert([byte[]]$b) { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,$b) }
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
$dn = 'CN=NTAuthCertificates,{0}' -f $pks
$o = [ADSI]('LDAP://' + $dn)
# 1. Precheck (read-only): exactly one value with that thumbprint; same CA name as an Enterprise CA; no Enterprise CA object and no AIA object carries it.
$vals = @($o.Properties['cACertificate'])
$match = @($vals | Where-Object { (Get-Cert ([byte[]]$_)).Thumbprint -eq $tp })
if ($match.Count -eq 0) { Exit-Result 0 'Result: nothing to do - that certificate is not in NTAuthCertificates.' }
if ($match.Count -gt 1) { Exit-Result 1 'Result: not fixed - more than one value has that thumbprint: check by hand. Nothing was changed.' }
$old = Get-Cert ([byte[]]$match[0])
$sameName = $false
foreach ($ca in ([ADSI]('LDAP://CN=Enrollment Services,{0}' -f $pks)).Children) {
    foreach ($c in @($ca.Properties['cACertificate'])) {
        $x = Get-Cert ([byte[]]$c)
        if ($x.Thumbprint -eq $tp) { Exit-Result 1 ('Result: not fixed - the Enterprise CA {0} still carries this certificate: it is not a leftover. Nothing was changed.' -f $ca.Properties['cn'][0]) }
        if ($x.Subject -eq $old.Subject) { $sameName = $true }
    }
}
if (-not $sameName) { Exit-Result 1 ('Result: not fixed - no Enterprise CA of this forest has the name {0}: this may be a third-party or standalone CA put into NTAuth on purpose. Nothing was changed.' -f $old.Subject) }
foreach ($a in ([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children) {
    foreach ($c in @($a.Properties['cACertificate'])) { if ((Get-Cert ([byte[]]$c)).Thumbprint -eq $tp) { Exit-Result 1 ('Result: not fixed - the AIA object {0} still holds this certificate: it may be an older generation that still signs valid certificates. Nothing was changed.' -f $a.Properties['cn'][0]) } }
}
Write-Output ('Before: NTAuthCertificates holds {0} value(s); the leftover is {1} (valid {2:yyyy-MM-dd} to {3:yyyy-MM-dd})' -f $vals.Count, $old.Subject, $old.NotBefore, $old.NotAfter)
# 2. Backup: every NTAuth value as a .cer file.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
foreach ($v in $vals) { $x = Get-Cert ([byte[]]$v); [IO.File]::WriteAllBytes((Join-Path $BackupPath ('ntauth-{0}.cer' -f $x.Thumbprint)), [byte[]]$v) }
$saved = Join-Path $BackupPath ('ntauth-{0}.cer' -f $tp)
if (-not (Test-Path -LiteralPath $saved)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup of {0} value(s) written to {1}' -f $vals.Count, $BackupPath)
# 3. Change: remove that one value.
$undo = 'Undo: certutil -dspublish -f "{0}" NTAuthCA' -f $saved
$changed = $true
[void]$o.Properties['cACertificate'].Remove($match[0])
$o.CommitChanges()
# 4. Verify: re-read; the value is gone and the others are still there.
$left = @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate'] | ForEach-Object { (Get-Cert ([byte[]]$_)).Thumbprint })
Write-Output ('After: NTAuthCertificates holds {0} value(s): {1}' -f $left.Count, ($left -join ', '))
if ($left -contains $tp) { Exit-Result 2 ('Result: stopped partway - the value is still there after the change. Every value before the change is in {0}.' -f $BackupPath) }
if ($left.Count -ne $vals.Count - 1) { Exit-Result 2 ('Result: stopped partway - expected {0} value(s) left, found {1}: put the missing values back from {2} (certutil -dspublish -f <file> NTAuthCA) and check by hand.' -f ($vals.Count - 1), $left.Count, $BackupPath) }
Exit-Result 0 'Result: fixed - the leftover certificate is no longer in NTAuthCertificates; computers drop it at their next policy refresh (certutil -pulse or gpupdate to hurry).'
```

### RP-05: Put the "Certificate Service DCOM Access" entry back into the machine-wide DCOM limits of a CA host (`Fix-CaDcomLimits.ps1`)
- Offered by the product: no, under revision: Repaired in FIX-6 for AUDIT-6B A6B-11; not offerable while its cause cannot be confirmed (docs/ROADMAP.md, engine gaps: reading the DCOM limits needs an owner decision) (refused while Certificate Services is not running; an undo command is printed; the backup is kept under ProgramData) and re-proven in the lab in FIX-6. Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2, D45): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `ca-dcom-limits-missing-entry`; class Repair
- Applies to:        `PERMISSION_DENIED`, topic `RPC_ACCESS_DENIED`.
- Where to run:      On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the CA host.
- Why it happens:    AD CS setup writes that group (S-1-5-32-574) into the machine-wide limits (HKLM\SOFTWARE\Microsoft\Ole, MachineAccessRestriction and MachineLaunchRestriction) once, and records that in the CA's SetupStatus flag SETUP_DCOM_SECURITY_UPDATED_FLAG. If the limits are later replaced (an in-place upgrade, a policy, a hand edit), the flag stays set and the CA never writes them again.
- Why the fix works: Clearing the flag makes the CA service write its DCOM security again at the next start; the restart applies it.
- Safety:            The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). The script stops without a change when both limits already carry the group's entry, when this is not a CA host, or when the group itself does not hold Authenticated Users (then the group is the cause: add the member instead, the Microsoft default). Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-05-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of HKLM\SOFTWARE\Microsoft\Ole and of the CA configuration key (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads both machine-wide limits (both carry the group's entry) and checks that CertSvc runs. Then run the health check as a normal user about a minute later: the "turned down this account's request to read the CA" finding is gone and the CA is read (in the lab both accounts' runs equalled the baseline).
- How to undo:       Run the line the script printed after "Undo:". It imports the saved Ole and CA configuration keys and restarts Certificate Services.
- Risk:              High: it changes machine-wide COM security of a CA host (through the CA's own setup step) and restarts the CA; it refuses when this is not a CA host or when the group lacks Authenticated Users (then the group is the cause).
- Restart impact:    Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after the restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried (here the script waits 10 seconds).
- Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; refused: a stopped CA, a host without Certificate Services, a second run)
- Earlier sessions:
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 (Skipped `PERMISSION_DENIED`, topic `RPC_ACCESS_DENIED` (normal user)) · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (reg import of the script backup and a CertSvc restart: the normal user is refused again; the script again)
  - Proven in lab (NIGHT-1): inject 2026-11-30 (the two faulty limit values written back) · detect 2026-11-30 (standard user refused, first cause right) · fix · verify · rollback 2026-11-30 (`reg import` of the script's own backup: refused again) · restore (script again) · `root-ca01`

```powershell
<#
Fix: the machine-wide DCOM limits of a CA host lack the "Certificate Service DCOM Access" entries, so normal users are refused
(0x80070005 / "RPC server unavailable" for non-administrators) while administrators can read the CA (fix script RP-05).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator. Restarts Certificate Services (seconds).
Example: .\Fix-CaDcomLimits.ps1

Why the fault happens: AD CS setup writes that group (S-1-5-32-574) into the machine-wide limits (HKLM\SOFTWARE\Microsoft\Ole,
MachineAccessRestriction and MachineLaunchRestriction) once, and records that in the CA's SetupStatus flag
SETUP_DCOM_SECURITY_UPDATED_FLAG. If the limits are later replaced (an in-place upgrade, a policy, a hand edit), the flag stays set and
the CA never writes them again.
Why the fix works: clearing the flag makes the CA service write its DCOM security again at the next start; the restart applies it.
Safety: the script stops without a change when both limits already carry the group's entry, when this is not a CA host, or when the
group itself does not hold Authenticated Users (then the group is the cause: add the member instead, the Microsoft default).
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it imports the saved keys and restarts Certificate Services.
#>
[CmdletBinding()]
param(
    # Folder for the backup of HKLM\SOFTWARE\Microsoft\Ole and of the CA configuration key (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-05-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# Certificate Services: its state is read every 2 seconds for up to 60 seconds; after a restart the CA itself is asked every 2 seconds for
# up to 60 seconds (it answers a second or two after the service reports Running).
function Get-SvcState { try { return [string](Get-Service -Name CertSvc).Status } catch { return 'Unknown' } }
function Wait-SvcState([string[]]$Wanted) {
    $now = Get-SvcState
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-SvcState }
    return $now
}
function Wait-CaAnswer {
    $caName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
    for ($i = 0; $i -lt 30; $i++) {
        if ($i -gt 0) { Start-Sleep -Seconds 2 }
        certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $caName) -ping 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    return $false
}
function Restart-CaService {
    try { (Get-Service -Name CertSvc).Stop() } catch { }
    $now = Wait-SvcState @('Stopped')
    if ($now -ne 'Stopped') { return ('Certificate Services did not stop within 60 seconds (state: {0}).' -f $now) }
    try { (Get-Service -Name CertSvc).Start() } catch { }
    $now = Wait-SvcState @('Running')
    if ($now -ne 'Running') { return ('Certificate Services is {0}, not Running, 60 seconds after the start; see the Application log (source CertificationAuthority).' -f $now) }
    if (-not (Wait-CaAnswer)) { return 'Certificate Services runs but the CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).' }
    return ''
}
$sid = 'S-1-5-32-574'
function Test-LimitEntry {
    $o = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Ole'
    $r = @{}
    foreach ($n in 'MachineAccessRestriction', 'MachineLaunchRestriction') {
        $sd = New-Object System.Security.AccessControl.RawSecurityDescriptor([byte[]]$o.$n, 0)
        $r[$n] = (@($sd.DiscretionaryAcl | Where-Object { $_.SecurityIdentifier.Value -eq $sid }).Count -gt 0)
    }
    return $r
}
# 1. Precheck (read-only): a CA host; the limits lack the entry; the group holds Authenticated Users.
$svc = Get-Service -Name CertSvc -ErrorAction SilentlyContinue
if ($null -eq $svc) { Exit-Result 1 'Result: not fixed - this computer has no Certificate Services: run the script on the CA host named in the finding. Nothing was changed.' }
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): this script restarts it, which would start a CA that may be stopped on purpose. Start the CA first if it should run, then run the script again. Nothing was changed.' -f $svcState) }
$before = Test-LimitEntry
Write-Output ('Before: MachineAccessRestriction has the entry: {0}; MachineLaunchRestriction has the entry: {1}' -f $before.MachineAccessRestriction, $before.MachineLaunchRestriction)
if ($before.MachineAccessRestriction -and $before.MachineLaunchRestriction) { Exit-Result 0 'Result: nothing to do - both machine-wide limits already carry the Certificate Service DCOM Access entry.' }
$members = @()
try { $members = @(Get-LocalGroupMember -SID $sid | ForEach-Object { $_.SID.Value }) } catch { Exit-Result 1 ('Result: not fixed - the group {0} could not be read ({1}); nothing was changed.' -f $sid, $_.Exception.Message) }
if ($members -notcontains 'S-1-5-11') { Exit-Result 1 'Result: not fixed - the group "Certificate Service DCOM Access" does not hold Authenticated Users: that is the cause to repair first (add it back; it is the Microsoft default). Nothing was changed.' }
$status = [int64](Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').SetupStatus
Write-Output ('SetupStatus 0x{0:x}; SETUP_DCOM_SECURITY_UPDATED_FLAG set: {1}' -f $status, (($status -band 0x2000) -ne 0))
# 2. Backup: the Ole key and the CA configuration key.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($backupSid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($backupSid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
reg.exe export 'HKLM\SOFTWARE\Microsoft\Ole' (Join-Path $BackupPath 'ole-before.reg') /y | Out-Null
reg.exe export 'HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration' (Join-Path $BackupPath 'certsvc-config-before.reg') /y | Out-Null
if (-not (Test-Path (Join-Path $BackupPath 'ole-before.reg'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = 'Undo: reg.exe import "{0}"; reg.exe import "{1}"; Restart-Service -Name CertSvc; $ok = $false; for ($i = 0; $i -lt 30 -and -not $ok; $i++) {{ Start-Sleep -Seconds 2; certutil -config (''{{0}}\{{1}}'' -f $env:COMPUTERNAME, (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'').Active) -ping 2>&1 | Out-Null; $ok = ($LASTEXITCODE -eq 0) }}; if ($ok) {{ ''The CA answers again.'' }} else {{ ''The CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).'' }}' -f (Join-Path $BackupPath 'ole-before.reg'), (Join-Path $BackupPath 'certsvc-config-before.reg')
# 3. Change: clear the setup flag, then restart the CA service so that it writes its DCOM security again.
$changed = $true
certutil -setreg SetupStatus -SETUP_DCOM_SECURITY_UPDATED_FLAG | Out-Null
$restartProblem = Restart-CaService
if ($restartProblem) { Exit-Result 2 ('Result: stopped partway - the change is made, but {0} The state before the change is in {1}.' -f $restartProblem, $BackupPath) }
# 4. Verify: both limits now carry the entry; the service runs.
$after = Test-LimitEntry
Write-Output ('After: MachineAccessRestriction has the entry: {0}; MachineLaunchRestriction has the entry: {1}; SetupStatus 0x{2:x}; CertSvc {3}' -f $after.MachineAccessRestriction, $after.MachineLaunchRestriction, (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').SetupStatus, (Get-Service CertSvc).Status)
if (-not ($after.MachineAccessRestriction -and $after.MachineLaunchRestriction)) { Exit-Result 2 ('Result: stopped partway - the entries were not written: restore the backup (reg import) and use Component Services > My Computer > COM Security > Edit Limits instead. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - both machine-wide DCOM limits carry the Certificate Service DCOM Access entry and the CA runs; normal users can read the CA again.'
```

### RP-06: Turn on CA auditing (audit filter and the "Certification Services" audit subcategory) (`Fix-CaAuditing.ps1`)
- Offered by the product: no, under revision: Repaired in FIX-6 for AUDIT-6B A6B-11 and A6B-12 (refused while Certificate Services is not running; the audit policy is read as a number from an auditpol backup, the same in every display language; the entry says that a chosen subset of categories is replaced by all of them; an undo command is printed; the backup is kept under ProgramData) and re-proven in the lab in FIX-6. Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2, D45): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `ca-audit-filter-incomplete`; class Repair
- Applies to:        `NOT_CONFIGURED`, topic `CA_AUDIT_OFF`.
- Where to run:      On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the CA host.
- Why it happens:    AD CS setup leaves auditing off. Two switches are needed: the CA decides what to audit (AuditFilter, 127 = all seven event groups: start/stop, backup/restore, certificate requests, revocation and CRLs, CA security, key archival, CA configuration), and Windows decides whether the Security log records it (the Object Access subcategory "Certification Services"). Either one off = no events.
- Why the fix works: Both switches on, then a service restart so the CA reads its filter. The filter becomes 127 (all seven event groups): a filter chosen on purpose to audit only some groups is replaced by all of them; the script says so before the change and its undo puts the old value back.
- Safety:            The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). It sets the audit filter to 127 (every CA event category): a filter chosen to audit only some categories is replaced by all of them. The script changes nothing when both switches are already on. If a Group Policy sets the audit policy (Advanced Audit Policy Configuration), set the subcategory there instead: the script reports when its setting did not stick. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-06-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the old AuditFilter value and of the audit policy (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads AuditFilter (127) and the audit subcategory (Success and Failure) and looks for event 4880 in the Security log. Then run the health check as an administrator: the Warning "CA auditing is off" is gone for that CA (a normal user gets "needs rights" either way).
- How to undo:       Run the line the script printed after "Undo:". It puts the old audit filter back (or removes it when it was not set), restores the saved audit policy and restarts Certificate Services.
- Risk:              Low: it turns on auditing that Microsoft recommends; the CA restarts for about a second and the Security log receives more events.
- Restart impact:    Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after the restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried.
- Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; refused: a stopped CA, a host without Certificate Services, a second run)
- Earlier sessions:
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 (Warning `NOT_CONFIGURED`, topic `CA_AUDIT_OFF` (administrator)) · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (the script backup restored (AuditFilter removed, auditpol /restore, CertSvc restart): the real fault is back)
  - Proven in lab (NIGHT-1, 2026-11-30): found as the real state of both legacy CAs (auditing off) · not detected by the product (N1-10) · fix on `sub-ca01` (event 4880 logged afterwards) · verify · rollback (value removed, `auditpol /restore` of the script backup) to the lab baseline. The first run stopped at its backup step (argument quoting) before any change; fixed
  - FIX-2 (2026-11-30): **now detected** as administrator on both legacy CAs (Warning `NOT_CONFIGURED`, topic CA_AUDIT_OFF, first cause "never turned on", Most likely); after this script the warning was gone for `sub-ca01`; rolled back to the baseline (auditing off). A normal user gets "Needs rights".

```powershell
<#
Fix: Certificate Services does not audit (the CA's AuditFilter is 0 or missing, or the "Certification Services" audit subcategory is
off) (fix script RP-06).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator. Restarts Certificate Services (seconds).
Example: .\Fix-CaAuditing.ps1

Why the fault happens: AD CS setup leaves auditing off. Two switches are needed: the CA decides what to audit (AuditFilter, 127 = all seven
event groups: start/stop, backup/restore, certificate requests, revocation and CRLs, CA security, key archival, CA configuration), and
Windows decides whether the Security log records it (the Object Access subcategory "Certification Services"). Either one off = no events.
Why the fix works: both switches on, then a service restart so the CA reads its filter. The filter becomes 127 (all seven groups): an audit
filter that was chosen on purpose to audit only some groups is REPLACED by all of them (the script says so before the change; the undo puts
the old value back).
Safety: the script changes nothing when both switches are already on. If a Group Policy sets the audit policy (Advanced Audit Policy
Configuration), set the subcategory there instead: the script reports when its setting did not stick right after the change; a Group Policy
that overrides it later is not seen by the script (run the health check again after the next policy refresh).
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it puts the old audit filter and the saved audit policy back and restarts Certificate Services.
#>
[CmdletBinding()]
param(
    # Folder for the backup of the old AuditFilter value and of the audit policy (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-06-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# Certificate Services: its state is read every 2 seconds for up to 60 seconds; after a restart the CA itself is asked every 2 seconds for
# up to 60 seconds (it answers a second or two after the service reports Running).
function Get-SvcState { try { return [string](Get-Service -Name CertSvc).Status } catch { return 'Unknown' } }
function Wait-SvcState([string[]]$Wanted) {
    $now = Get-SvcState
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-SvcState }
    return $now
}
function Wait-CaAnswer {
    $caName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
    for ($i = 0; $i -lt 30; $i++) {
        if ($i -gt 0) { Start-Sleep -Seconds 2 }
        certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $caName) -ping 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    return $false
}
function Restart-CaService {
    try { (Get-Service -Name CertSvc).Stop() } catch { }
    $now = Wait-SvcState @('Stopped')
    if ($now -ne 'Stopped') { return ('Certificate Services did not stop within 60 seconds (state: {0}).' -f $now) }
    try { (Get-Service -Name CertSvc).Start() } catch { }
    $now = Wait-SvcState @('Running')
    if ($now -ne 'Running') { return ('Certificate Services is {0}, not Running, 60 seconds after the start; see the Application log (source CertificationAuthority).' -f $now) }
    if (-not (Wait-CaAnswer)) { return 'Certificate Services runs but the CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).' }
    return ''
}
$subGuid = '{0CCE9221-69AE-11D9-BED3-505054503030}'   # the "Certification Services" subcategory (same in every Windows language)
$svc = Get-Service -Name CertSvc -ErrorAction SilentlyContinue
if ($null -eq $svc) { Exit-Result 1 'Result: not fixed - this computer has no Certificate Services: run the script on the CA host named in the finding. Nothing was changed.' }
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): this script restarts it, which would start a CA that may be stopped on purpose. Start the CA first if it should run, then run the script again. Nothing was changed.' -f $svcState) }
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$key = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}' -f $ca
# The audit policy is read from an auditpol backup file: its "Setting Value" column is a number (0 none, 1 success, 2 failure, 3 both) in every
# Windows display language, unlike the text auditpol prints.
function Get-SubSetting {
    $t = Join-Path $env:TEMP ('auditpol-read-{0}.csv' -f [guid]::NewGuid())
    try {
        auditpol /backup "/file:$t" | Out-Null
        $rows = @(Import-Csv -LiteralPath $t)
        if ($rows.Count -eq 0 -or $null -eq $rows[0].PSObject.Properties['Setting Value'] -or $null -eq $rows[0].PSObject.Properties['Subcategory GUID']) { Exit-Result 1 'Result: not fixed - the audit policy could not be read in a form this script understands. Nothing was changed.' }
        $row = @($rows | Where-Object { ([string]$_.'Subcategory GUID').Trim('{}') -eq $subGuid.Trim('{}') }) | Select-Object -First 1
        if ($null -eq $row) { return 0 }
        return [int]$row.'Setting Value'
    }
    finally { Remove-Item -LiteralPath $t -ErrorAction SilentlyContinue }
}
$names = @('No Auditing', 'Success', 'Failure', 'Success and Failure')
# 1. Precheck (read-only).
$filter = (Get-ItemProperty $key).AuditFilter
$sub = Get-SubSetting
Write-Output ('Before: AuditFilter = {0}; audit subcategory Certification Services = {1}' -f $(if ($null -eq $filter) { '(not set)' } else { $filter }), $names[$sub])
if ($filter -eq 127 -and $sub -eq 3) { Exit-Result 0 'Result: nothing to do - CA auditing is already complete.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
('AuditFilter={0}' -f $(if ($null -eq $filter) { 'absent' } else { $filter })) | Out-File (Join-Path $BackupPath 'auditfilter-before.txt')
$bp = Join-Path $BackupPath 'auditpol-before.csv'
auditpol /backup "/file:$bp" | Out-Null
if (-not (Test-Path $bp)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
if ($null -ne $filter -and [int]$filter -ne 0 -and [int]$filter -ne 127) { Write-Output ('Note: the audit filter {0} audits only some event groups (a choice someone may have made on purpose); it is REPLACED by 127 (all seven groups). The undo below puts {0} back.' -f $filter) }
$undoAf = $(if ($null -eq $filter) { 'Remove-ItemProperty -Path ''{0}'' -Name AuditFilter' -f $key } else { 'Set-ItemProperty -Path ''{0}'' -Name AuditFilter -Type DWord -Value {1}' -f $key, $filter })
$undo = 'Undo: {0}; auditpol /restore "/file:{1}"; Restart-Service -Name CertSvc; $ok = $false; for ($i = 0; $i -lt 30 -and -not $ok; $i++) {{ Start-Sleep -Seconds 2; certutil -config (''{{0}}\{{1}}'' -f $env:COMPUTERNAME, (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'').Active) -ping 2>&1 | Out-Null; $ok = ($LASTEXITCODE -eq 0) }}; if ($ok) {{ ''The CA answers again.'' }} else {{ ''The CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).'' }}' -f $undoAf, $bp
# 3. Change.
$changed = $true
certutil -setreg CA\AuditFilter 127 | Out-Null
auditpol /set /subcategory:"$subGuid" /success:enable /failure:enable | Out-Null
$restartProblem = Restart-CaService
if ($restartProblem) { Exit-Result 2 ('Result: stopped partway - the change is made, but {0} The state before the change is in {1}.' -f $restartProblem, $BackupPath) }
# 4. Verify.
$f2 = (Get-ItemProperty $key).AuditFilter
$s2 = Get-SubSetting
$ev = Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4880; StartTime = (Get-Date).AddMinutes(-2) } -MaxEvents 1 -ErrorAction SilentlyContinue
Write-Output ('After: AuditFilter = {0}; audit subcategory Certification Services = {1}; CertSvc {2}; event 4880 (service started) logged: {3}' -f $f2, $names[$s2], (Get-Service CertSvc).Status, [bool]$ev)
if ($f2 -ne 127) { Exit-Result 2 ('Result: stopped partway - AuditFilter was not set. The state before the change is in {0}.' -f $BackupPath) }
if ($s2 -ne 3) { Exit-Result 2 ('Result: stopped partway - the audit subcategory did not stick (a Group Policy probably sets the audit policy: set "Audit Certification Services" there). The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the CA audits all seven event groups and the Security log records them.'
```

### RP-07: Clear the ESC6 policy flag (subject alternative names from request attributes) (`Fix-CaSanAttributeFlag.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ca-esc6-flag-set`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-esc6-flag-set`; class Repair
- Applies to:        `CONFIG_RISK`, topic `ESC6`.
- Where to run:      On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the CA host.
- Why it happens:    The flag is set by hand, usually after an old guide for adding names to web server certificates. It turns every template into one where the requester chooses the name. (Microsoft's May 2022 update makes the CA put the requester's SID into the certificate, which limits but does not remove the risk.)
- Why the fix works: Clearing the flag makes the CA ignore SAN request attributes; names come only from the template rules again.
- Safety:            The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). The script changes nothing when the flag is clear. Requests that relied on SAN attributes (rare, old web server procedures) must use a template that lets the requester supply the name instead. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-07-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the CA's policy-module registry key (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads EditFlags (the flag is clear, the other flags are unchanged) and checks that CertSvc runs. Then run the health check as an administrator: the Fail "accepts subject alternative names from request attributes" is gone.
- How to undo:       Run the line the script printed after "Undo:". It puts the saved value back and restarts Certificate Services.
- Risk:              Medium: the CA restarts, and any request that relied on putting names into request attributes (an old web server procedure) stops working, which is the point.
- Restart impact:    Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after the restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried.
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Finding with the confirmed cause in the administrator run, old and new build (a standard user gets "needs rights" for CA-side settings)) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (on the sub CA host: refused with exit code 1 and nothing changed on a computer without Certificate Services (and, for RP-09, for a default administrator and while the CA was stopped); fixed (exit 0) with the new restart (stop, start, then the CA asked every 2 seconds until it answered); the printed undo line run (exit 0, "The CA answers again."), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); every CA-side value equal to the saved baseline, Certificate Services running; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run (reg import of the backup, CertSvc restarted), the fault back, then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; refused: a stopped CA, a host without Certificate Services, a second run)
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 (Fail `CONFIG_RISK`, topic `ESC6` (administrator)) · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (reg import of the script backup and a CertSvc restart: the flag is back)
  - Proven in lab (NIGHT-1, 2026-11-30): inject (flag set on `sub-ca01`) · not detected (CA-side ESC6 is listed as not checked by this tool) · fix · verify (flags exactly as before) · rollback = the inject
  - FIX-2 (2026-11-30, re-inject): **now detected** as administrator: Fail `CONFIG_RISK` High, Confirmed, topic ESC6; a normal user gets "Needs rights" (`PERMISSION_DENIED`, exit 6). Fixed by this script.

```powershell
<#
Fix: the CA's policy module has EDITF_ATTRIBUTESUBJECTALTNAME2 set (the "ESC6" pattern): any requester may put a subject alternative name
into the request ATTRIBUTES (san:upn=...) for any template the CA issues, and the CA writes it into the certificate (fix script RP-07).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator (and CA administrator). Restarts Certificate
Services (seconds).
Example: .\Fix-CaSanAttributeFlag.ps1

Why the fault happens: the flag is set by hand, usually after an old guide for adding names to web server certificates. It turns every
template into one where the requester chooses the name. (Microsoft's May 2022 update makes the CA put the requester's SID into the
certificate, which limits but does not remove the risk.)
Why the fix works: clearing the flag makes the CA ignore SAN request attributes; names come only from the template rules again.
Safety: the script changes nothing when the flag is clear. Requests that relied on SAN attributes (rare, old web server procedures)
must use a template that lets the requester supply the name instead.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the value before the change, and the printed undo line writes it back and restarts Certificate Services).
Undo: the script prints the exact command at the end ("Undo: ..."): it puts the saved value back and restarts Certificate Services.
#>
[CmdletBinding()]
param(
    # Folder for the backup of the CA's policy-module registry key (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-07-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# Certificate Services: its state is read every 2 seconds for up to 60 seconds; after a restart the CA itself is asked every 2 seconds for
# up to 60 seconds (it answers a second or two after the service reports Running).
function Get-SvcState { try { return [string](Get-Service -Name CertSvc).Status } catch { return 'Unknown' } }
function Wait-SvcState([string[]]$Wanted) {
    $now = Get-SvcState
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-SvcState }
    return $now
}
function Wait-CaAnswer {
    $caName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
    for ($i = 0; $i -lt 30; $i++) {
        if ($i -gt 0) { Start-Sleep -Seconds 2 }
        certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $caName) -ping 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    return $false
}
function Restart-CaService {
    try { (Get-Service -Name CertSvc).Stop() } catch { }
    $now = Wait-SvcState @('Stopped')
    if ($now -ne 'Stopped') { return ('Certificate Services did not stop within 60 seconds (state: {0}).' -f $now) }
    try { (Get-Service -Name CertSvc).Start() } catch { }
    $now = Wait-SvcState @('Running')
    if ($now -ne 'Running') { return ('Certificate Services is {0}, not Running, 60 seconds after the start; see the Application log (source CertificationAuthority).' -f $now) }
    if (-not (Wait-CaAnswer)) { return 'Certificate Services runs but the CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).' }
    return ''
}
$flag = 0x40000
$svc = Get-Service -Name CertSvc -ErrorAction SilentlyContinue
if ($null -eq $svc) { Exit-Result 1 'Result: not fixed - this computer has no Certificate Services: run the script on the CA host named in the finding. Nothing was changed.' }
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): this script restarts it, which would start a CA that may be stopped on purpose. Start the CA first if it should run, then run the script again. Nothing was changed.' -f $svcState) }
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$pk = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}\PolicyModules\CertificateAuthority_MicrosoftDefault.Policy' -f $ca
$active = [string](Get-ItemProperty ('HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}\PolicyModules' -f $ca)).Active
if ($active -ne 'CertificateAuthority_MicrosoftDefault.Policy') { Exit-Result 1 ('Result: not fixed - the active policy module of this CA is {0}, which is not the Microsoft default policy module this script changes. Nothing was changed.' -f $active) }
# 1. Precheck (read-only).
$ef = [int64](Get-ItemProperty $pk).EditFlags
Write-Output ('Before: EditFlags 0x{0:x}; EDITF_ATTRIBUTESUBJECTALTNAME2 set: {1}' -f $ef, (($ef -band $flag) -ne 0))
if (($ef -band $flag) -eq 0) { Exit-Result 0 'Result: nothing to do - the flag is not set.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$pkReg = $pk -replace '^HKLM:\\', 'HKLM\'
reg.exe export $pkReg (Join-Path $BackupPath 'policy-before.reg') /y | Out-Null
if (-not (Test-Path (Join-Path $BackupPath 'policy-before.reg'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = 'Undo: reg.exe import "{0}"; Restart-Service -Name CertSvc; $ok = $false; for ($i = 0; $i -lt 30 -and -not $ok; $i++) {{ Start-Sleep -Seconds 2; certutil -config (''{{0}}\{{1}}'' -f $env:COMPUTERNAME, (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'').Active) -ping 2>&1 | Out-Null; $ok = ($LASTEXITCODE -eq 0) }}; if ($ok) {{ ''The CA answers again.'' }} else {{ ''The CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).'' }}' -f (Join-Path $BackupPath 'policy-before.reg')
# 3. Change.
$changed = $true
certutil -setreg policy\EditFlags -EDITF_ATTRIBUTESUBJECTALTNAME2 | Out-Null
$restartProblem = Restart-CaService
if ($restartProblem) { Exit-Result 2 ('Result: stopped partway - the change is made, but {0} The state before the change is in {1}.' -f $restartProblem, $BackupPath) }
# 4. Verify.
$ef2 = [int64](Get-ItemProperty $pk).EditFlags
Write-Output ('After: EditFlags 0x{0:x}; flag set: {1}; CertSvc {2}' -f $ef2, (($ef2 -band $flag) -ne 0), (Get-Service CertSvc).Status)
if (($ef2 -band $flag) -ne 0) { Exit-Result 2 ('Result: stopped partway - the flag is still set. The state before the change is in {0}.' -f $BackupPath) }
if (($ef2 -bor $flag) -ne ($ef -bor $flag)) { Exit-Result 2 ('Result: stopped partway - other EditFlags changed too: restore the backup and check by hand. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the CA no longer takes subject alternative names from request attributes.'
```

### RP-08: Enforce encrypted certificate requests on the CA (ESC11) (`Fix-CaRequestEncryption.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ca-esc11-not-enforced`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-esc11-not-enforced`; class Repair
- Applies to:        `CONFIG_RISK`, topic `ESC11`.
- Where to run:      On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the CA host.
- Why it happens:    The flag is cleared by hand for very old clients (Windows XP/2003) that cannot encrypt, or a CA was installed before the default changed and never updated.
- Why the fix works: With the flag set the CA refuses requests that are not encrypted, which a relayed NTLM session cannot provide.
- Safety:            The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). The script changes nothing when the flag is set. Clients older than Windows Vista cannot enroll afterwards (none should exist). Clients that are not Windows and request certificates over RPC (DCOM), for example some network devices, appliances or third-party management tools, must use packet privacy as well: check them before the change (FIX-7, VERIFY-1). Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-08-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the old InterfaceFlags value (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads InterfaceFlags (the flag is set, the others unchanged) and checks that CertSvc runs. Then run the health check as an administrator: the Warning "does not require encrypted certificate requests over RPC" is gone.
- How to undo:       Run the line the script printed after "Undo:". It puts the saved value back and restarts Certificate Services.
- Risk:              Medium: the CA restarts, and clients older than Windows Vista can no longer enroll over RPC.
- Restart impact:    Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after the restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried.
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Finding with the confirmed cause in the administrator run, old and new build (a standard user gets "needs rights" for CA-side settings)) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (on the sub CA host: refused with exit code 1 and nothing changed on a computer without Certificate Services (and, for RP-09, for a default administrator and while the CA was stopped); fixed (exit 0) with the new restart (stop, start, then the CA asked every 2 seconds until it answered); the printed undo line run (exit 0, "The CA answers again."), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); every CA-side value equal to the saved baseline, Certificate Services running; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run (InterfaceFlags written back, CertSvc restarted), the fault back, then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; refused: a stopped CA, a host without Certificate Services, a second run)
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 (Warning `CONFIG_RISK`, topic `ESC11` (administrator)) · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (the old value from the script backup set again with certutil -setreg and a CertSvc restart: the flag is clear again)
  - Proven in lab (NIGHT-1, 2026-11-30): inject (flag cleared on `sub-ca01`) · not detected (CA-side ESC11, listed as not checked) · fix · verify · rollback = the inject
  - FIX-2 (2026-11-30, re-inject): **now detected** as administrator: Warning `CONFIG_RISK` High, Confirmed, topic ESC11; a normal user gets "Needs rights". Fixed by this script.

```powershell
<#
Fix: the CA does not require encrypted (packet privacy) RPC for certificate requests: IF_ENFORCEENCRYPTICERTREQUEST (0x200) is clear in
the CA's InterfaceFlags (the "ESC11" pattern): requests over plain RPC can be relayed (NTLM relay to the ICertPassage interface)
(fix script RP-08).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator. Restarts Certificate Services (seconds).
Example: .\Fix-CaRequestEncryption.ps1

Why the fault happens: the flag is cleared by hand for very old clients (Windows XP/2003) that cannot encrypt, or a CA was installed before
the default changed and never updated.
Why the fix works: with the flag set the CA refuses requests that are not encrypted, which a relayed NTLM session cannot provide.
Safety: the script changes nothing when the flag is set. Clients older than Windows Vista cannot enroll afterwards (none should exist).
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the value before the change, and the printed undo line writes it back and restarts Certificate Services).
Undo: the script prints the exact command at the end ("Undo: ..."): it puts the saved value back and restarts Certificate Services.
#>
[CmdletBinding()]
param(
    # Folder for the backup of the old InterfaceFlags value (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-08-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# Certificate Services: its state is read every 2 seconds for up to 60 seconds; after a restart the CA itself is asked every 2 seconds for
# up to 60 seconds (it answers a second or two after the service reports Running).
function Get-SvcState { try { return [string](Get-Service -Name CertSvc).Status } catch { return 'Unknown' } }
function Wait-SvcState([string[]]$Wanted) {
    $now = Get-SvcState
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-SvcState }
    return $now
}
function Wait-CaAnswer {
    $caName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
    for ($i = 0; $i -lt 30; $i++) {
        if ($i -gt 0) { Start-Sleep -Seconds 2 }
        certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $caName) -ping 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    return $false
}
function Restart-CaService {
    try { (Get-Service -Name CertSvc).Stop() } catch { }
    $now = Wait-SvcState @('Stopped')
    if ($now -ne 'Stopped') { return ('Certificate Services did not stop within 60 seconds (state: {0}).' -f $now) }
    try { (Get-Service -Name CertSvc).Start() } catch { }
    $now = Wait-SvcState @('Running')
    if ($now -ne 'Running') { return ('Certificate Services is {0}, not Running, 60 seconds after the start; see the Application log (source CertificationAuthority).' -f $now) }
    if (-not (Wait-CaAnswer)) { return 'Certificate Services runs but the CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).' }
    return ''
}
$flag = 0x200
$svc = Get-Service -Name CertSvc -ErrorAction SilentlyContinue
if ($null -eq $svc) { Exit-Result 1 'Result: not fixed - this computer has no Certificate Services: run the script on the CA host named in the finding. Nothing was changed.' }
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): this script restarts it, which would start a CA that may be stopped on purpose. Start the CA first if it should run, then run the script again. Nothing was changed.' -f $svcState) }
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$k = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}' -f $ca
# 1. Precheck (read-only).
$f = [int64](Get-ItemProperty $k).InterfaceFlags
Write-Output ('Before: InterfaceFlags 0x{0:x}; IF_ENFORCEENCRYPTICERTREQUEST set: {1}' -f $f, (($f -band $flag) -ne 0))
if (($f -band $flag) -ne 0) { Exit-Result 0 'Result: nothing to do - encryption is already enforced.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
('InterfaceFlags=0x{0:x}' -f $f) | Out-File (Join-Path $BackupPath 'interfaceflags-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'interfaceflags-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = 'Undo: Set-ItemProperty -Path ''{0}'' -Name InterfaceFlags -Type DWord -Value {1}; Restart-Service -Name CertSvc; $ok = $false; for ($i = 0; $i -lt 30 -and -not $ok; $i++) {{ Start-Sleep -Seconds 2; certutil -config (''{{0}}\{{1}}'' -f $env:COMPUTERNAME, (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'').Active) -ping 2>&1 | Out-Null; $ok = ($LASTEXITCODE -eq 0) }}; if ($ok) {{ ''The CA answers again.'' }} else {{ ''The CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).'' }}' -f $k, $f
# 3. Change.
$changed = $true
certutil -setreg CA\InterfaceFlags +IF_ENFORCEENCRYPTICERTREQUEST | Out-Null
$restartProblem = Restart-CaService
if ($restartProblem) { Exit-Result 2 ('Result: stopped partway - the change is made, but {0} The state before the change is in {1}.' -f $restartProblem, $BackupPath) }
# 4. Verify.
$f2 = [int64](Get-ItemProperty $k).InterfaceFlags
Write-Output ('After: InterfaceFlags 0x{0:x}; enforced: {1}; CertSvc {2}' -f $f2, (($f2 -band $flag) -ne 0), (Get-Service CertSvc).Status)
if (($f2 -band $flag) -eq 0) { Exit-Result 2 ('Result: stopped partway - the flag is still clear. The state before the change is in {0}.' -f $BackupPath) }
if ($f2 -ne ($f -bor $flag)) { Exit-Result 2 ('Result: stopped partway - other InterfaceFlags changed too: check by hand. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the CA accepts only encrypted certificate requests.'
```

### RP-09: Take the CA management rights from a broad group (ESC7) (`Fix-CaSecurityEntry.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ca-manager-broad-group`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-manager-broad-group`; class Repair
- Applies to:        `CONFIG_RISK`, topic `ESC7`, message like "* hold Manage CA on *"; or `CONFIG_RISK`, topic `ESC7`, message like "Broad groups hold CA management rights on *".
- Where to run:      On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the CA host.
- Why it happens:    A broad group was given Manage CA or Issue and Manage Certificates by mistake (often while testing, or to "make enrollment work"), usually on the same entry that gives it Request Certificates.
- Why the fix works: The CA reads its own security when it starts. The script takes only Manage CA and Issue and Manage Certificates from the group's Allow entries and keeps every other right of those entries (Read and Request Certificates stay), then restarts the CA so the new security applies.
- Safety:            The script refuses the CA's default administrators (local Administrators, Domain Admins, Enterprise Admins), a change that would leave nobody with "Manage CA", and a CA whose Certificate Services is not running (a restart would start a CA that may be stopped on purpose). It changes nothing when the principal holds neither right. Security tools: it rewrites the CA's security value in the registry of a CA host and restarts Certificate Services; monitoring of tier-0 servers may report both, which is expected. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-Sid` (required): The SID of the group to take the CA management rights from, from the finding (S-1-5-...); filled only when the finding names exactly one group. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-09-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the CA's security value. Under ProgramData, not TEMP: the undo needs this file, and TEMP is per account and cleaned by tools. Delete it when the undo is no longer needed (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after it has read the CA security again: the group holds neither management right, every other right of its entries is still there, every other entry is unchanged, and CertSvc runs. A second run says "Result: nothing to do". Then run the health check as an administrator: the Fail naming that group ("review pattern ESC7") is gone.
- How to undo:       Run the line the script printed after "Undo:". It writes the saved security value back and restarts Certificate Services.
- Risk:              Medium: the group loses its CA management rights (that is the point) and the CA restarts; its other rights stay, and the script refuses the default administrator groups, a change that leaves nobody with "Manage CA", and a stopped CA.
- Restart impact:    Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after the restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried.
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Finding with the confirmed cause in the administrator run, old and new build (a standard user gets "needs rights" for CA-side settings)) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (on the sub CA host: refused with exit code 1 and nothing changed on a computer without Certificate Services (and, for RP-09, for a default administrator and while the CA was stopped); fixed (exit 0) with the new restart (stop, start, then the CA asked every 2 seconds until it answered); the printed undo line run (exit 0, "The CA answers again."), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); every CA-side value equal to the saved baseline, Certificate Services running; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run (the saved CA security value written back, CertSvc restarted), the fault back, then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; a combined entry (Request Certificates and Manage CA) kept Request Certificates; refused: Domain Admins, a stopped CA, a second run)
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 (Warning `CONFIG_RISK`, topic `ESC7` (administrator)) · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (the saved Security value from the script backup written back and a CertSvc restart: the entry is back)
  - Proven in lab (NIGHT-1, 2026-11-30): inject (empty test group given Manage CA on `sub-ca01`) · not detected (CA-side ESC7, listed as not checked) · fix · verify (security descriptor exactly as before) · rollback (script backup written back: entry back) · restore
  - FIX-2 (2026-11-30, re-inject): **now detected** as administrator: Warning `CONFIG_RISK` ReviewRequired naming the test group, topic ESC7, first cause "test or leftover entry" (the name is test-like); a normal user gets "Needs rights". Fixed by this script, descriptor byte-equal to the backup.

```powershell
<#
Fix: a broad group (Authenticated Users, Domain Users, Everyone and the like) holds "Manage CA" or "Issue and Manage Certificates" in the
CA's own security (the "ESC7" pattern): anyone in it can change the CA's configuration, approve pending requests or issue failed ones
(fix script RP-09).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator (and CA administrator). Restarts Certificate
Services (seconds).
Example: .\Fix-CaSecurityEntry.ps1 -Sid S-1-5-11

Why the fault happens: a broad group was given Manage CA or Issue and Manage Certificates by mistake, usually on the same entry that gives
it Request Certificates.
Why the fix works: the CA reads its own security when it starts. The script takes only the two management rights from the group's Allow
entries; the other rights of those entries are kept (Read and Request Certificates stay); then the CA restarts.
Safety: refused for the CA's default administrators (local Administrators, Domain Admins, Enterprise Admins), for a change that would
leave nobody with "Manage CA", and while Certificate Services is not running (a restart would start a CA that may be stopped on purpose).
Nothing changes when the group holds neither right.
Security tools: the script rewrites the CA's security value in the registry and restarts Certificate Services; monitoring of tier-0
servers may report both, which is expected.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the value before the change, and the printed undo line writes it back and restarts Certificate Services).
Undo: the script prints the exact command at the end ("Undo: ..."): it writes the saved value back and restarts Certificate Services.
#>
[CmdletBinding()]
param(
    # The SID of the group to take the CA management rights from, from the finding (S-1-5-...); filled only when the finding names exactly one group.
    [Parameter(Mandatory = $true)][ValidatePattern('^S-1-[0-9-]+$')][string]$Sid,
    # Folder for the backup of the CA's security value (created when needed). Under ProgramData, not TEMP: the undo needs this file, and TEMP is per account and cleaned by tools.
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-09-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# Certificate Services: its state is read every 2 seconds for up to 60 seconds; after a restart the CA itself is asked every 2 seconds for
# up to 60 seconds (it answers a second or two after the service reports Running).
function Get-SvcState { try { return [string](Get-Service -Name CertSvc).Status } catch { return 'Unknown' } }
function Wait-SvcState([string[]]$Wanted) {
    $now = Get-SvcState
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-SvcState }
    return $now
}
function Wait-CaAnswer {
    $caName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
    for ($i = 0; $i -lt 30; $i++) {
        if ($i -gt 0) { Start-Sleep -Seconds 2 }
        certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $caName) -ping 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    return $false
}
function Restart-CaService {
    try { (Get-Service -Name CertSvc).Stop() } catch { }
    $now = Wait-SvcState @('Stopped')
    if ($now -ne 'Stopped') { return ('Certificate Services did not stop within 60 seconds (state: {0}).' -f $now) }
    try { (Get-Service -Name CertSvc).Start() } catch { }
    $now = Wait-SvcState @('Running')
    if ($now -ne 'Running') { return ('Certificate Services is {0}, not Running, 60 seconds after the start; see the Application log (source CertificationAuthority).' -f $now) }
    if (-not (Wait-CaAnswer)) { return 'Certificate Services runs but the CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).' }
    return ''
}
$svc = Get-Service -Name CertSvc -ErrorAction SilentlyContinue
if ($null -eq $svc) { Exit-Result 1 'Result: not fixed - this computer has no Certificate Services: run the script on the CA host named in the finding. Nothing was changed.' }
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$k = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}' -f $ca
function Get-Name([string]$s) { try { (New-Object System.Security.Principal.SecurityIdentifier($s)).Translate([System.Security.Principal.NTAccount]).Value } catch { $s } }
function Get-Text($sd) { @($sd.DiscretionaryAcl | ForEach-Object { '{0} {1} mask 0x{2:x}' -f $_.AceQualifier, (Get-Name $_.SecurityIdentifier.Value), $_.AccessMask }) -join '; ' }
function Test-Manage($a) { $a.AceQualifier -eq 'AccessAllowed' -and (($a.AccessMask -band 3) -ne 0) }
function Get-Rest($sd) { @($sd.DiscretionaryAcl | Where-Object { $_.SecurityIdentifier.Value -eq $Sid } | ForEach-Object { '{0}:0x{1:x}' -f $_.AceQualifier, ($_.AccessMask -band (-bnot 3)) } | Where-Object { $_ -notmatch ':0x0$' } | Sort-Object) -join ',' }
function Get-Others($sd) { @($sd.DiscretionaryAcl | Where-Object { $_.SecurityIdentifier.Value -ne $Sid } | ForEach-Object { '{0}|{1}|0x{2:x}|{3}' -f $_.AceQualifier, $_.SecurityIdentifier.Value, $_.AccessMask, $_.AceFlags }) -join ';' }
# 1. Precheck (read-only): not a default administrator; Certificate Services runs; the group holds a management right; somebody else keeps "Manage CA".
if ($Sid -eq 'S-1-5-32-544' -or $Sid -eq 'S-1-5-18' -or $Sid -match '^S-1-5-21-\d+-\d+-\d+-(512|519)$') { Exit-Result 1 ('Result: not fixed - {0} is one of the CA''s default administrators: remove it in the CA console only if you really mean it. Nothing was changed.' -f (Get-Name $Sid)) }
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): this script restarts it, which would start a CA that may be stopped on purpose. Start the CA first if it should run, then run the script again. Nothing was changed.' -f $svcState) }
$bytes = [byte[]](Get-ItemProperty $k).Security
$sd = New-Object System.Security.AccessControl.RawSecurityDescriptor($bytes, 0)
Write-Output ('Before: {0}' -f (Get-Text $sd))
$hits = @($sd.DiscretionaryAcl | Where-Object { $_.SecurityIdentifier.Value -eq $Sid -and (Test-Manage $_) })
if ($hits.Count -eq 0) { Exit-Result 0 ('Result: nothing to do - {0} holds no CA management right.' -f (Get-Name $Sid)) }
$otherManagers = @($sd.DiscretionaryAcl | Where-Object { $_.SecurityIdentifier.Value -ne $Sid -and $_.AceQualifier -eq 'AccessAllowed' -and (($_.AccessMask -band 1) -ne 0) })
if ($otherManagers.Count -eq 0) { Exit-Result 1 'Result: not fixed - nobody else holds "Manage CA": this change would leave the CA without a manager. Nothing was changed.' }
$keep = Get-Rest $sd; $others = Get-Others $sd
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($backupSid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($backupSid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$bin = Join-Path $BackupPath 'ca-security-before.bin'
[IO.File]::WriteAllBytes($bin, $bytes)
(Get-Text $sd) | Out-File (Join-Path $BackupPath 'ca-security-before.txt')
if (-not (Test-Path $bin)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = 'Undo: Set-ItemProperty -Path ''{0}'' -Name Security -Type Binary -Value ([IO.File]::ReadAllBytes(''{1}'')); Restart-Service -Name CertSvc; $ok = $false; for ($i = 0; $i -lt 30 -and -not $ok; $i++) {{ Start-Sleep -Seconds 2; certutil -config (''{{0}}\{{1}}'' -f $env:COMPUTERNAME, (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'').Active) -ping 2>&1 | Out-Null; $ok = ($LASTEXITCODE -eq 0) }}; if ($ok) {{ ''The CA answers again.'' }} else {{ ''The CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).'' }}' -f $k.Replace("'", "''"), $bin.Replace("'", "''")
# 3. Change: take Manage CA (1) and Issue and Manage Certificates (2) from the group's Allow entries; the other rights of that entry are kept.
$changed = $true
for ($i = $sd.DiscretionaryAcl.Count - 1; $i -ge 0; $i--) {
    $a = $sd.DiscretionaryAcl[$i]
    if ($a.SecurityIdentifier.Value -eq $Sid -and (Test-Manage $a)) {
        $rest = $a.AccessMask -band (-bnot 3)
        if ($rest -eq 0) { $sd.DiscretionaryAcl.RemoveAce($i) } else { $a.AccessMask = $rest }
    }
}
$out = New-Object byte[] $sd.BinaryLength; $sd.GetBinaryForm($out, 0)
Set-ItemProperty -Path $k -Name Security -Value $out -Type Binary
$restartProblem = Restart-CaService
if ($restartProblem) { Exit-Result 2 ('Result: stopped partway - the change is made, but {0} The state before the change is in {1}.' -f $restartProblem, $BackupPath) }
# 4. Verify: no management right for the group; its other rights and every other entry unchanged; the CA runs.
$sd2 = New-Object System.Security.AccessControl.RawSecurityDescriptor([byte[]](Get-ItemProperty $k).Security, 0)
Write-Output ('After: {0}; CertSvc {1}' -f (Get-Text $sd2), (Get-Service CertSvc).Status)
if (@($sd2.DiscretionaryAcl | Where-Object { $_.SecurityIdentifier.Value -eq $Sid -and (Test-Manage $_) }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - the group still holds a management right. The state before the change is in {0}.' -f $BackupPath) }
if ((Get-Rest $sd2) -ne $keep -or (Get-Others $sd2) -ne $others) { Exit-Result 2 ('Result: stopped partway - another right or entry changed: put the saved value back with the Undo line below. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} no longer manages the CA; its other rights are kept ({1}).' -f (Get-Name $Sid), $(if ($keep) { $keep } else { 'none' }))
```

### RP-10: Add an Enterprise CA's current certificate to NTAuth (`Fix-NtAuthMissing.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ntauth-missing-ca-certificate`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ntauth-missing-ca-certificate`; class Repair
- Applies to:        `NOT_DISCOVERED`, topic `NTAUTH_MISSING`.
- Where to run:      On any domain-joined computer, in Windows PowerShell 5.1, with the CA certificate exported to a file first.
- Rights needed:     Enterprise Admins (write on CN=NTAuthCertificates in the Configuration partition).
- Why it happens:    The value was removed by a cleanup, or the CA certificate was renewed and the new one never published (an Enterprise CA publishes it at install and renewal only when the account has the rights).
- Why the fix works: Certutil -dspublish adds exactly that certificate to the object; domain controllers and clients pick it up at their next policy refresh (about 8 hours, or gpupdate /force; certutil -pulse on a client).
- Safety:            The script adds only a certificate that an Enterprise CA object of this forest carries (its current CA certificate) and that has not expired. Putting any other CA into NTAuth would let it issue sign-in certificates for the forest, so that is refused. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-CertificateFile` (required): Path of the CA certificate file (.cer, DER or Base64) of the CA named in the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-10-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of every NTAuth value as a .cer file (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads NTAuthCertificates: the certificate is there and every earlier value too. Then run the health check: the Warning "The current CA certificate of ... was not found in NTAuthCertificates" is gone (certutil -pulse refreshes this computer's copy; in the lab the run then equalled the baseline).
- How to undo:       Remove that one value from cACertificate of CN=NTAuthCertificates again (certutil -viewdelstore on that object and pick the certificate; only for a test).
- Risk:              Medium: domain controllers then accept sign-in certificates from that CA forest-wide; the script adds only the current certificate of an Enterprise CA of this forest that has not expired.
- Restart impact:    None: no service restarts; domain controllers pick the value up at their next policy refresh (about 8 hours, or gpupdate /force).
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Warning with the confirmed cause, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (the value removed again (the HowToUndo, the same action as the inject), the fault back; refused with exit code 1 and nothing changed for a certificate that no Enterprise CA carries (the offline root); fixed (exit 0, 4 to 5 values); fixed again (exit 0); a second run said nothing to do (exit 0); the same five values as before (sorted hash equal; the directory returns them in another order, which carries no meaning); final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the value removed again (the same action as the inject), then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (the value removed again (the same action as the inject), then the script again)
  - Proven in lab (NIGHT-1, 2026-11-30): inject (current `Example-Sub-CA` certificate removed from NTAuth) · detect (both accounts, Warning, Confirmed; generic topic, N1-11) · fix · verify · rollback = the inject

```powershell
<#
Fix: the current certificate of an Enterprise CA is missing from NTAuthCertificates, so domain controllers reject sign-in with
certificates it issues (smart card, PKINIT, Windows Hello for Business certificate trust, 802.1X with certificate mapping) (fix script RP-10).
Run on a domain-joined computer as an Enterprise Admin, in Windows PowerShell 5.1. Adds one value to a forest-wide AD object.
Example: .\Fix-NtAuthMissing.ps1 -CertificateFile C:\Temp\Example-Sub-CA.cer
(Export the CA certificate first, for example: certutil -ca.cert C:\Temp\Example-Sub-CA.cer on the CA host, or from the CA's AIA object.)

Why the fault happens: the value was removed by a cleanup, or the CA certificate was renewed and the new one never published (an Enterprise
CA publishes it at install and renewal only when the account has the rights).
Why the fix works: certutil -dspublish adds exactly that certificate to the object; domain controllers and clients pick it up at their next
policy refresh (about 8 hours, or gpupdate /force; certutil -pulse on a client).
Safety: the script adds only a certificate that an Enterprise CA object of this forest carries (its current CA certificate) and that has
not expired. Putting any other CA into NTAuth would let it issue sign-in certificates for the forest, so that is refused.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every NTAuth value before the change).
Undo: certutil -viewdelstore "ldap:///CN=NTAuthCertificates,CN=Public Key Services,CN=Services,<configuration DN>?cACertificate?base?objectClass=certificationAuthority"
and select that certificate (only for a test).
#>
[CmdletBinding()]
param(
    # Path of the CA certificate file (.cer, DER or Base64) of the CA named in the finding.
    [Parameter(Mandatory = $true)][string]$CertificateFile,
    # Folder for the backup of every NTAuth value as a .cer file (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-10-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
function Get-Cert([byte[]]$b) { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,$b) }
$file = (Resolve-Path -LiteralPath $CertificateFile).Path
$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($file)
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
$dn = 'CN=NTAuthCertificates,{0}' -f $pks
$o = [ADSI]('LDAP://' + $dn)
# 1. Precheck (read-only): not there yet; an Enterprise CA object of this forest carries this exact certificate; not expired.
$tps = @($o.Properties['cACertificate'] | ForEach-Object { (Get-Cert ([byte[]]$_)).Thumbprint })
Write-Output ('Before: NTAuthCertificates holds {0} value(s); certificate {1} ({2})' -f $tps.Count, $cert.Thumbprint, $cert.Subject)
if ($tps -contains $cert.Thumbprint) { Exit-Result 0 'Result: nothing to do - the certificate is already in NTAuthCertificates.' }
$owner = $null
foreach ($ca in ([ADSI]('LDAP://CN=Enrollment Services,{0}' -f $pks)).Children) {
    foreach ($c in @($ca.Properties['cACertificate'])) { if ((Get-Cert ([byte[]]$c)).Thumbprint -eq $cert.Thumbprint) { $owner = [string]$ca.Properties['cn'][0] } }
}
if (-not $owner) { Exit-Result 1 'Result: not fixed - no Enterprise CA of this forest carries this certificate: adding another CA to NTAuth would let it issue sign-in certificates. Nothing was changed.' }
if ($cert.NotAfter -lt (Get-Date)) { Exit-Result 1 ('Result: not fixed - the certificate expired on {0:yyyy-MM-dd}. Nothing was changed.' -f $cert.NotAfter) }
# 2. Backup: the current values.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
foreach ($v in @($o.Properties['cACertificate'])) { $x = Get-Cert ([byte[]]$v); [IO.File]::WriteAllBytes((Join-Path $BackupPath ('ntauth-{0}.cer' -f $x.Thumbprint)), [byte[]]$v) }
('NTAuth before: {0}' -f ($tps -join ', ')) | Out-File (Join-Path $BackupPath 'ntauth-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'ntauth-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup of {0} value(s) written to {1}' -f $tps.Count, $BackupPath)
# 3. Change.
$changed = $true
certutil -dspublish -f $file NTAuthCA | Out-Null
$code = $LASTEXITCODE
# 4. Verify.
$now = @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate'] | ForEach-Object { (Get-Cert ([byte[]]$_)).Thumbprint })
Write-Output ('After: NTAuthCertificates holds {0} value(s); added certificate present: {1}' -f $now.Count, ($now -contains $cert.Thumbprint))
if ($now -notcontains $cert.Thumbprint) { Exit-Result 2 ('Result: stopped partway - the certificate was not added (certutil ended with {0}). The NTAuth values before the change are in {1}.' -f $code, $BackupPath) }
if (@($tps | Where-Object { $now -notcontains $_ }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - a value that was there before is missing now: restore it from {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - the certificate of {0} is in NTAuthCertificates; domain controllers trust it for sign-in after their next policy refresh (gpupdate /force to hurry).' -f $owner)
```

### RP-11: Add the current certificate of a subordinate CA to its AIA object in Active Directory (`Fix-AiaMissing.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`aia-missing-ca-certificate`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `aia-missing-ca-certificate`; class Repair
- Applies to:        `NOT_DISCOVERED`, topic `AD_CA_CERT_NOT_PUBLISHED`, message like "*not found in the AIA container*"; or `CONFIG_MISMATCH`, message like "The current certificate of * is in NTAuth but not in the AIA container*".
- Where to run:      On any domain-joined computer, in Windows PowerShell 5.1.
- Rights needed:     Enterprise Admins (or write rights on that AIA object, and on the AIA container when the object must be created).
- Why it happens:    A cleanup removed the value or the object, or a renewed CA certificate was never published (the CA publishes at install and renewal only when the account has the rights).
- Why the fix works: Certutil -dspublish with the type SubCA writes exactly that certificate to the CA's AIA object and to no other container; nothing else changes. When the object itself was deleted, certutil creates it again and gives Full Control to the Cert Publishers group, which lets the CA renew.
- Safety:            The script takes the certificate from the CA's own Enrollment Services object (a file is accepted only when it is that same certificate), refuses a CA name that is not exactly one Enterprise CA of this forest, an expired certificate and a self-signed one: it never publishes a root, because a root decides forest-wide trust. Nothing is removed. Security tools: directory monitoring records one change on the AIA object, made with certutil; that is expected. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-CAName` (required): The CA's name (the name of its Enrollment Services object), from the finding, for example Example-Sub-CA. · `-CertificateFile` (optional): Optional: a CA certificate file; it is used only when it is the certificate the CA's Enrollment Services object carries. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-11-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the AIA object's values and of the added certificate as .cer files. Under ProgramData, not TEMP: the undo reads the added certificate from it, and TEMP is per account and cleaned by tools. Delete it when the undo is no longer needed (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after it has read the AIA object again and found the certificate and every earlier value; a second run says "Result: nothing to do". Then run the health check: the Warning "was not found in the AIA container" is gone (certutil -pulse refreshes this computer's CA store).
- How to undo:       Run the line the script printed after "Undo:". It removes exactly the value the script added, from the copy in the backup folder, or deletes the AIA object when the script created it.
- Risk:              Medium: it writes to a forest-wide directory object that every client reads when it builds chains over LDAP; it adds only the current, unexpired certificate of an Enterprise subordinate CA of this forest, as that CA's own object carries it, and never a root.
- Restart impact:    None: no service restarts.
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Warning with the confirmed cause, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (the printed undo line run (exit 0, PutEx delete of the added value), the fault back; refused with exit code 1 and nothing changed for a CA name that does not exist and for a root CA; fixed (exit 0); fixed again (exit 0); a second run said nothing to do (exit 0); the object restored, every value and the security descriptor equal to the state before the cycle; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run (PutEx delete of the added value), the fault back, then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; refused: a self-signed root, a file of another CA, an unknown CA name, a second run)
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 (Warning `NOT_DISCOVERED`, topic `AD_CA_CERT_NOT_PUBLISHED` (administrator and normal user); Warning `CONFIG_MISMATCH`, topic `NTAUTH_AIA_MISMATCH` (administrator and normal user)) · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (the added value removed again, then the script again)
  - Proven in lab (NIGHT-1, 2026-11-30): inject (the AIA object held only the older generation; AD refuses an empty value) · detect (both accounts) · fix · verify · rollback = the inject
  - FIX-2 (2026-11-30, re-inject): the finding now says "The current certificate of ... is in NTAuth but not in the AIA container" and ranks "never published or removed" first, Most likely (N1-12 fixed). The `AD_CA_CERT_NOT_PUBLISHED` companion still ranks "never published (offline root ...)" first: noted.

```powershell
<#
Fix: the current certificate of an Enterprise subordinate CA is missing from its object in the AIA container
(CN=<CA>,CN=AIA,CN=Public Key Services), so clients that build chains from LDAP (and the CA's own ldap:///...CN=AIA... addresses)
cannot find the issuer certificate (fix script RP-11).
Run on a domain-joined computer as an Enterprise Admin (or with write rights on that AIA object), in Windows PowerShell 5.1.
Example: .\Fix-AiaMissing.ps1 -CAName 'Example-Sub-CA'
The certificate is taken from the CA's own Enrollment Services object; -CertificateFile is accepted only when it is that same certificate.

Why the fault happens: a cleanup removed the value or the object, or a renewed CA certificate was never published (the CA publishes at
install and renewal only when the account has the rights).
Why the fix works: certutil -dspublish with the type SubCA writes exactly that certificate to the CA's AIA object and to no other
container. When the object itself was deleted, certutil creates it again and gives Full Control to Cert Publishers, which lets the CA renew.
Safety: only the current, unexpired certificate of an Enterprise CA of this forest, as that CA's own Enrollment Services object carries
it, and only a subordinate CA's: a self-signed certificate is refused, because publishing a root decides forest-wide trust. A CA name that
is not exactly one Enterprise CA, a file of another CA and a value that is already there are refused. Nothing is removed.
Security tools: directory monitoring records one change on the AIA object, made with certutil; that is expected.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every value before the change, and the printed undo line takes the added certificate off again).
Undo: the script prints the exact command at the end ("Undo: ..."): it removes the one value it added, from the copy in the backup
folder, or deletes the object when the script created it.
#>
[CmdletBinding()]
param(
    # The CA's name (the name of its Enrollment Services object), from the finding, for example Example-Sub-CA.
    [Parameter(Mandatory = $true)][string]$CAName,
    # Optional: a CA certificate file; it is used only when it is the certificate the CA's Enrollment Services object carries.
    [string]$CertificateFile = '',
    # Folder for the backup of the AIA object's values and of the added certificate as .cer files (created when needed). Under ProgramData, not TEMP: the undo reads the added certificate from it, and TEMP is per account and cleaned by tools.
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-11-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
function Get-Cert([byte[]]$b) { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,$b) }
function Get-Literal([string]$s) { "'" + $s.Replace("'", "''") + "'" }
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
# 1. Precheck (read-only): exactly one Enterprise CA of that name; the certificate its object carries; a subordinate CA; not expired;
#    the AIA object of that name does not hold it yet.
$es = @(([ADSI]('LDAP://CN=Enrollment Services,{0}' -f $pks)).Children | Where-Object { [string]$_.Properties['cn'][0] -eq $CAName })
if ($es.Count -ne 1) { Exit-Result 1 ('Result: not fixed - no Enterprise CA of this forest is named "{0}" (objects found: {1}). Nothing was changed.' -f $CAName, $es.Count) }
$carried = @($es[0].Properties['cACertificate'] | ForEach-Object { Get-Cert ([byte[]]$_) })
if ($carried.Count -eq 0) { Exit-Result 1 ('Result: not fixed - the Enrollment Services object of {0} carries no certificate. Nothing was changed.' -f $CAName) }
$cert = @($carried | Sort-Object NotAfter -Descending)[0]
if ($CertificateFile) {
    $file = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2((Resolve-Path -LiteralPath $CertificateFile).Path)
    $cert = @($carried | Where-Object { $_.Thumbprint -eq $file.Thumbprint })[0]
    if ($null -eq $cert) { Exit-Result 1 ('Result: not fixed - the file ({0}) is not the certificate the Enrollment Services object of {1} carries. Nothing was changed.' -f $file.Thumbprint, $CAName) }
}
$bc = $cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.19' }
if ($null -eq $bc -or -not ([System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension]$bc).CertificateAuthority) { Exit-Result 1 'Result: not fixed - the certificate is not a CA certificate. Nothing was changed.' }
if ($cert.Subject -eq $cert.Issuer) { Exit-Result 1 'Result: not fixed - the certificate is self-signed (a root CA): publishing a root decides forest-wide trust, so this script never does it. Use the guided steps. Nothing was changed.' }
if ($cert.NotAfter -lt (Get-Date)) { Exit-Result 1 ('Result: not fixed - the certificate expired on {0:yyyy-MM-dd}. Nothing was changed.' -f $cert.NotAfter) }
$sn = $cert.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false)
if ($sn -ne $CAName) { Exit-Result 1 ('Result: not fixed - the certificate''s name ({0}) differs from the CA''s object name ({1}), so certutil would write another object. Use the guided steps. Nothing was changed.' -f $sn, $CAName) }
$dn = 'CN={0},CN=AIA,{1}' -f $CAName, $pks
$exists = [ADSI]::Exists('LDAP://' + $dn)
$vals = @(); if ($exists) { $vals = @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate']) }
$tps = @($vals | ForEach-Object { (Get-Cert ([byte[]]$_)).Thumbprint })
Write-Output ('Before: AIA object {0} exists: {1}; values: {2}; certificate of {0}: {3} (valid to {4:yyyy-MM-dd})' -f $CAName, $exists, $(if ($tps) { $tps -join ', ' } else { 'none' }), $cert.Thumbprint, $cert.NotAfter)
if ($tps -contains $cert.Thumbprint) { Exit-Result 0 'Result: nothing to do - the certificate is already in its AIA object.' }
# 2. Backup: every value the object holds now, and the certificate that will be added.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
foreach ($v in $vals) { $x = Get-Cert ([byte[]]$v); [IO.File]::WriteAllBytes((Join-Path $BackupPath ('aia-{0}.cer' -f $x.Thumbprint)), [byte[]]$v) }
$added = Join-Path $BackupPath ('added-{0}.cer' -f $cert.Thumbprint)
[IO.File]::WriteAllBytes($added, $cert.RawData)
('AIA object {0} existed: {1}; values: {2}; added: {3}' -f $dn, $exists, ($tps -join ', '), $cert.Thumbprint) | Out-File (Join-Path $BackupPath 'aia-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'aia-before.txt')) -or -not (Test-Path $added)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = $(if ($exists) { 'Undo: $o = [ADSI]{0}; $o.PutEx(4, ''cACertificate'', @(,[byte[]][IO.File]::ReadAllBytes({1}))); $o.SetInfo()' -f (Get-Literal ('LDAP://' + $dn)), (Get-Literal $added) } else { 'Undo: ([ADSI]{0}).Delete(''certificationAuthority'', {1})' -f (Get-Literal ('LDAP://CN=AIA,' + $pks)), (Get-Literal ('CN=' + $CAName)) })
# 3. Change: the certificate from the CA's own object, published as a subordinate CA certificate (AIA container only).
$changed = $true
& certutil.exe -dspublish -f $added SubCA | Out-Null
$code = $LASTEXITCODE
# 4. Verify: read the object again (certutil's text is not read; only its exit code).
$now = @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate'] | ForEach-Object { (Get-Cert ([byte[]]$_)).Thumbprint })
Write-Output ('After: values {0}' -f ($now -join ', '))
if ($code -ne 0 -or $now -notcontains $cert.Thumbprint) { Exit-Result 2 ('Result: stopped partway - certutil ended with {0} and the certificate is {1} in the AIA object. The values before the change are in {2}.' -f $code, $(if ($now -contains $cert.Thumbprint) { 'now' } else { 'not' }), $BackupPath) }
if (@($tps | Where-Object { $now -notcontains $_ }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - a value that was there before is missing now: restore it from {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - the certificate is in the AIA object of {0}.' -f $CAName)
```

### RP-12: Remove a published template name that has no template object (`Fix-TemplateNameWithoutObject.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`template-name-without-object`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `template-name-without-object`; class Repair
- Applies to:        `NOT_DISCOVERED`, topic `TEMPLATE_OBJECT_MISSING`.
- Where to run:      On any domain-joined computer, in Windows PowerShell 5.1. The template name is in the finding's evidence.
- Rights needed:     Enterprise Admins (or write rights on the CA's Enrollment Services object).
- Why it happens:    The template object was deleted (or renamed) in AD while the CA kept its name in the list, or a name was typed by hand.
- Why the fix works: Removing exactly that name from the list makes AD and the CA agree again; the CA reloads its list within minutes. The same change is "Certificate Templates > Delete" in the CA console.
- Safety:            The script removes the name only when no template object of that name exists; it changes nothing when the name is not listed. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-CaName` (required): The CA's name (the Enrollment Services object's name), from the finding, for example Example-Sub-CA. · `-TemplateName` (required): The template name on that CA's list that has no template object, from the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-12-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the CA's template list (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads the CA's list: the name is gone and nothing else changed. Then run the health check: the Warning "publishes 1 template name(s) for which no template object exists" is gone.
- How to undo:       Add the name back to certificateTemplates of the Enrollment Services object (only for a test).
- Risk:              Low: the name points at nothing that can be issued; a name whose template object exists is refused.
- Restart impact:    None: no service restarts; the CA reloads its list within minutes.
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Warning with the confirmed cause, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (the name added back (the HowToUndo, the same action as the inject), the fault back; refused with exit code 1 and nothing changed for a name that has a template object and for a CA that does not exist; fixed (exit 0, 24 to 23 names); fixed again (exit 0); a second run said nothing to do (exit 0); the list equal to the saved one (23 names); final runs of both accounts equal to the baseline except the legacy root CRL crossing 75 percent of its lifetime (time); backup folder for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the name added back (the same action as the inject), then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (the name added back (the same action as the inject), then the script again)
  - Proven in lab (NIGHT-1, 2026-11-30): inject (a test name added to `Example-Sub-CA`'s list) · detect (both accounts, but at the wrong scale: parser defect N1-13) · fix · verify · rollback = the inject

```powershell
<#
Fix: an Enterprise CA's list of templates to issue (certificateTemplates on its Enrollment Services object) names a template that has no
template object in AD. Clients cannot enroll for it and the CA cannot issue it; it is noise that hides real changes (fix script RP-12).
Run on a domain-joined computer as an Enterprise Admin (or with write rights on that Enrollment Services object), in Windows PowerShell 5.1.
Example: .\Fix-TemplateNameWithoutObject.ps1 -CaName Example-Sub-CA -TemplateName OldTemplate

Why the fault happens: the template object was deleted (or renamed) in AD while the CA kept its name in the list, or a name was typed by hand.
Why the fix works: removing exactly that name from the list makes AD and the CA agree again; the CA reloads its list within minutes. The same
change is "Certificate Templates > Delete" in the CA console.
Safety: the script removes the name only when no template object of that name exists; it changes nothing when the name is not listed.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the list before the change).
Undo: add the name back to certificateTemplates (only for a test).
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name), from the finding, for example Example-Sub-CA.
    [Parameter(Mandatory = $true)][string]$CaName,
    # The template name on that CA's list that has no template object, from the finding.
    [Parameter(Mandatory = $true)][string]$TemplateName,
    # Folder for the backup of the CA's template list (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-12-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$esDn = 'CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,{1}' -f $CaName, $cfg
# 1. Precheck (read-only): the CA object exists, the name is in its list, and no template object of that name exists.
if (-not [ADSI]::Exists('LDAP://' + $esDn)) { Exit-Result 1 ('Result: not fixed - no Enterprise CA named {0}. Nothing was changed.' -f $CaName) }
$es = [ADSI]('LDAP://' + $esDn)
$list = @($es.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('Before: {0} lists {1} template name(s)' -f $CaName, $list.Count)
if ($list -notcontains $TemplateName) { Exit-Result 0 ('Result: nothing to do - {0} does not list {1}.' -f $CaName, $TemplateName) }
if ([ADSI]::Exists(('LDAP://CN={0},CN=Certificate Templates,CN=Public Key Services,CN=Services,{1}' -f $TemplateName, $cfg))) { Exit-Result 1 ('Result: not fixed - a template object {0} exists: this is not a name without an object. Nothing was changed.' -f $TemplateName) }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$list | Out-File (Join-Path $BackupPath 'certificateTemplates-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'certificateTemplates-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup of {0} name(s) written to {1}' -f $list.Count, $BackupPath)
# 3. Change.
$changed = $true
[void]$es.Properties['certificateTemplates'].Remove($TemplateName)
$es.CommitChanges()
# 4. Verify.
$now = @(([ADSI]('LDAP://' + $esDn)).Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('After: {0} lists {1} template name(s); {2} present: {3}' -f $CaName, $now.Count, $TemplateName, ($now -contains $TemplateName))
if ($now -contains $TemplateName) { Exit-Result 2 ('Result: stopped partway - the name is still listed after the change. The list before the change is in {0}.' -f $BackupPath) }
if ($now.Count -ne $list.Count - 1) { Exit-Result 2 ('Result: stopped partway - the list changed more than expected: restore it from {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} no longer lists {1}; the CA reloads its list within minutes.' -f $CaName, $TemplateName)
```

### RP-13: Write the CA's current CRL back into Active Directory when AD serves an older one (`Fix-StaleCrlInAd.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ad-crl-older-than-ca`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ad-crl-older-than-ca`; class Repair
- Applies to:        `STALE_DATA`, topic `CRL_STALE`, message like "ldap:///*".
- Where to run:      On an admin workstation or the CA host, in Windows PowerShell 5.1 (the CA's CertEnroll folder is read over \\<CA host>\ADMIN$).
- Rights needed:     Local administrator on the CA host and Enterprise Admins (write on the CA's CDP object).
- Why it happens:    Publication to AD failed (the CA could not reach a domain controller, rights on the CDP object, replication), or an old CRL was written back by hand or by a restore.
- Why the fix works: The CA's current CRL files in CertEnroll are what it last signed; certutil -dspublish writes exactly those bytes into the CA's CDP object, without making a new CRL.
- Safety:            The script writes only when AD differs from the CA's own files and the CA's file is the NEWER CRL (a higher CRL number); it never replaces a newer CRL in AD with an older file. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-CaHost` (required): The CA host's DNS name, from the finding (its CertEnroll folder is read over \\<host>\ADMIN$). · `-CaName` (required): The CA's name as in its CDP object and CRL file names (a CA renewed with a new key adds (1), (2) ...), for example Example-Sub-CA. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-13-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the CRLs that AD serves now (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads the CDP object: AD holds the same base and delta CRL as the CA (numbers shown in hexadecimal, as in the finding). Then run the health check: the Warning "ldap:///... serves delta CRL number ... but the CA holds number ..." is gone.
- How to undo:       certutil -dspublish -f <backup folder>\ad-delta-before.crl (or ad-base-before.crl) <CA host short name> (only for a test).
- Risk:              Low: it writes the CA's own signed CRL into its CDP object and never replaces a newer CRL with an older one.
- Restart impact:    None: no service restarts and no new CRL is made.
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Warning PUBLICATION_FAIL with the confirmed cause, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (the fault made in AD only (an older, still valid delta CRL of the CA written into its CDP object; no CRL made on the CA); the HowToUndo (certutil -dspublish -f of the saved older delta, exit 0) put the fault back; refused with exit code 1 and nothing changed for a CDP object that does not exist; fixed (exit 0, delta 1D to 1E); fixed again (exit 0); a second run said nothing to do (exit 0); base, delta and security descriptor equal to the state before the cycle; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (certutil -dspublish -f of the saved older delta from the backup folder (the HowToUndo): AD held the older delta again; then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (the saved older delta CRL from the script backup written back with certutil -dspublish, then the script again)
  - Proven in lab (NIGHT-1, 2026-11-30): inject (newer delta CRL published, the older one written back to AD) · detect (both accounts, `STALE_DATA`) · fix · verify · rollback = the inject. The first version ran inside a remote session on the CA host and could not reach AD (no second hop); it now runs from a workstation

```powershell
<#
Fix: the CRL that Active Directory serves for a CA (its CDP object, certificateRevocationList or deltaRevocationList) is older than the CRL
the CA itself holds: LDAP clients get stale revocation data, and once its next-update time passes, revocation checks fail (fix script RP-13).
Run on an admin workstation or the CA host, in Windows PowerShell 5.1, as an account that is local administrator on the CA host (it reads
the CertEnroll folder over the admin share) and may write the CA's CDP object in AD (Enterprise Admins).
Example: .\Fix-StaleCrlInAd.ps1 -CaHost sub-ca01.corp.example.test -CaName Example-Sub-CA

Why the fault happens: publication to AD failed (the CA could not reach a domain controller, rights on the CDP object, replication), or an
old CRL was written back by hand or by a restore.
Why the fix works: the CA's current CRL files in CertEnroll are what it last signed; certutil -dspublish writes exactly those bytes into the
CA's CDP object, without making a new CRL.
Safety: the script writes only when AD differs from the CA's own files and the CA's file is the NEWER CRL (a higher CRL number); it never
replaces a newer CRL in AD with an older file.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the CRLs that AD served before the change).
Undo: write the saved old CRL back: certutil -dspublish -f <backup folder>\ad-base-before.crl (or ad-delta-before.crl) <CA host short name>
(only for a test).
#>
[CmdletBinding()]
param(
    # The CA host's DNS name, from the finding (its CertEnroll folder is read over \\<host>\ADMIN$).
    [Parameter(Mandatory = $true)][string]$CaHost,
    # The CA's name as in its CDP object and CRL file names (a CA renewed with a new key adds (1), (2) ...), for example Example-Sub-CA.
    [Parameter(Mandatory = $true)][string]$CaName,
    # Folder for the backup of the CRLs that AD serves now (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-13-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$short = ($CaHost -split '\.')[0]
$dir = '\\{0}\ADMIN$\System32\CertSrv\CertEnroll' -f $CaHost
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$dn = 'CN={0},CN={1},CN=CDP,CN=Public Key Services,CN=Services,{2}' -f $CaName, $short, $cfg
function Get-CrlNumber([byte[]]$b) {
    if ($null -eq $b -or $b.Count -lt 10) { return -1 }
    $f = Join-Path $env:TEMP ('crl-{0}.tmp' -f [guid]::NewGuid().ToString('N')); [IO.File]::WriteAllBytes($f, $b)
    $line = [string](certutil -dump $f | Select-String '^\s*CRL Number=' | Select-Object -First 1).Line; Remove-Item $f
    if ($line -match '=\s*([0-9a-fA-F]+)') { return [Convert]::ToInt64($Matches[1], 16) } else { return -1 }
}
function Format-No([int64]$x) { if ($x -lt 0) { 'none' } else { '{0:X2}' -f $x } }   # hexadecimal, as the CRL and the health check show it
function Test-SameBytes([byte[]]$a, [byte[]]$b) { if ($null -eq $a -or $null -eq $b -or $a.Count -ne $b.Count) { return $false }; for ($i = 0; $i -lt $a.Count; $i++) { if ($a[$i] -ne $b[$i]) { return $false } }; return $true }
# 1. Precheck (read-only): compare the CA's files with AD.
if (-not [ADSI]::Exists('LDAP://' + $dn)) { Exit-Result 1 ('Result: not fixed - no CDP object {0}: check -CaHost and -CaName. Nothing was changed.' -f $dn) }
$fBase = Join-Path $dir ('{0}.crl' -f $CaName); $fDelta = Join-Path $dir ('{0}+.crl' -f $CaName)
if (-not (Test-Path -LiteralPath $fBase)) { Exit-Result 1 ('Result: not fixed - {0} not found: check -CaName and that this account is an administrator of {1}. Nothing was changed.' -f $fBase, $CaHost) }
$o = [ADSI]('LDAP://' + $dn)
$adBase = [byte[]]$o.Properties['certificateRevocationList'].Value; $adDelta = [byte[]]$o.Properties['deltaRevocationList'].Value
$caBase = [IO.File]::ReadAllBytes($fBase); $caDelta = $null; if (Test-Path -LiteralPath $fDelta) { $caDelta = [IO.File]::ReadAllBytes($fDelta) }
$n = @{ AdBase = (Get-CrlNumber $adBase); CaBase = (Get-CrlNumber $caBase); AdDelta = (Get-CrlNumber $adDelta); CaDelta = (Get-CrlNumber $caDelta) }
Write-Output ('Before: base CRL number in AD {0} / on the CA {1}; delta in AD {2} / on the CA {3}' -f (Format-No $n.AdBase), (Format-No $n.CaBase), (Format-No $n.AdDelta), (Format-No $n.CaDelta))
$doBase = -not (Test-SameBytes $adBase $caBase) -and $n.CaBase -gt $n.AdBase
$doDelta = ($null -ne $caDelta) -and -not (Test-SameBytes $adDelta $caDelta) -and $n.CaDelta -gt $n.AdDelta
if (-not $doBase -and -not $doDelta) { Exit-Result 0 'Result: nothing to do - AD does not hold an older CRL than the CA''s own files.' }
# 2. Backup: what AD serves now.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
if ($adBase) { [IO.File]::WriteAllBytes((Join-Path $BackupPath 'ad-base-before.crl'), $adBase) }
if ($adDelta) { [IO.File]::WriteAllBytes((Join-Path $BackupPath 'ad-delta-before.crl'), $adDelta) }
('AD base {0}, delta {1}; CA base {2}, delta {3}' -f (Format-No $n.AdBase), (Format-No $n.AdDelta), (Format-No $n.CaBase), (Format-No $n.CaDelta)) | Out-File (Join-Path $BackupPath 'crl-numbers-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'crl-numbers-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change: write the CA's current files into its CDP object.
$changed = $true
if ($doBase) { certutil -dspublish -f $fBase $short | Out-Null }
if ($doDelta) { certutil -dspublish -f $fDelta $short | Out-Null }
# 4. Verify.
$o2 = [ADSI]('LDAP://' + $dn)
$b2 = [byte[]]$o2.Properties['certificateRevocationList'].Value; $d2 = [byte[]]$o2.Properties['deltaRevocationList'].Value
Write-Output ('After: base CRL number in AD {0}; delta in AD {1}' -f (Format-No (Get-CrlNumber $b2)), (Format-No (Get-CrlNumber $d2)))
if ($doBase -and -not (Test-SameBytes $b2 $caBase)) { Exit-Result 2 ('Result: stopped partway - AD still does not hold the CA''s base CRL. The CRLs AD served before are in {0}.' -f $BackupPath) }
if ($doDelta -and -not (Test-SameBytes $d2 $caDelta)) { Exit-Result 2 ('Result: stopped partway - AD still does not hold the CA''s delta CRL. The CRLs AD served before are in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - AD serves the same CRLs as the CA.'
```

### RP-14: Remove a broad group's enroll or write rights from a risky template (`Fix-TemplateBroadRights.ps1`)
- Offered by the product: no, under revision: FIX-8 (D32, D33): the script text changed and was proven live from the catalog, but no live run can offer it: template risk findings are Referenced (effective access is not computed, Audit 2 M11) and only a Confirmed finding gets a cause (AUDIT-6A A6A-17). Waits for an owner decision. NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `template-broad-rights`; class Repair
- Applies to:        `CONFIG_RISK`, topic `ESC1`; or `CONFIG_RISK`, topic `ESC2`; or `CONFIG_RISK`, topic `ESC3`; or `CONFIG_RISK`, topic `ESC4`; or `CONFIG_RISK`, topic `ESC9`; or `CONFIG_RISK`, topic `ESC13`; or `CONFIG_RISK`, topic `ESC15`.
- Where to run:      On any domain-joined computer, in Windows PowerShell 5.1.
- Rights needed:     Enterprise Admins (or write rights on the template's security).
- Why it happens:    A template is duplicated from one meant for everybody, or a broad group is added "for testing" and never removed; the dangerous part is the combination with a setting such as "supply in the request", Any Purpose, the Certificate Request Agent EKU, no security extension or an issuance policy linked to a group.
- Why the fix works: Without the broad group, only the accounts that really need the certificate may enroll (or change the template), so the pattern no longer applies to every user. Add the right narrow group first if real users depend on the template.
- Safety:            A broad WRITE right is always removed (nobody needs it). A broad ENROLL right is removed only when the template also has one of the dangerous settings above and neither manager approval nor an authorised signature is required: templates meant for everybody (such as the built-in User or Computer templates) are left alone. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-TemplateName` (required): The template's name (cn, as in the finding; not the display name with spaces), for example ExampleWebServerCopy. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-14-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the template's access rules (SDDL) (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads the template's security: no broad group may write, and (when a dangerous setting exists) none may enroll. Then run the health check: the template's "review pattern ESC..." finding is gone.
- How to undo:       Write back the saved security: $o = [ADSI]'LDAP://<template DN>'; $o.ObjectSecurity.SetSecurityDescriptorSddlForm((Get-Content '<backup folder>\<template>-dacl-before.sddl.txt'), 'Access'); $o.CommitChanges() (only for a test).
- Risk:              Medium: accounts that enrolled through the broad group lose access (add a narrow group first if real users depend on the template); a template with no dangerous setting is left alone.
- Restart impact:    None: no service restarts; the change applies at the next enrollment.
- Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 · fix 2026-11-30 · verify 2026-12-01 · undo 2026-12-01 (the saved SDDL written back on an enroll case (ESC1) and a write case (ESC4): the grants were back; the script again)
- Earlier sessions:
  - Proven in lab (NIGHT-1, 2026-11-30): on six test templates (ESC1, ESC2, ESC3, ESC4, ESC9, ESC13) published on `Example-Sub-CA`: detect (both accounts) · fix · verify (finding gone) · rollback on ESC1 (saved SDDL written back: finding back) · fix again · templates deleted. The first version also removed the Authenticated Users read right (the .NET name GenericAll includes read bits); the bit test was corrected before the runs that count
  - FIX-2 (2026-11-30): ESC15 test template (schema 1, server authentication only, subject from the request, Domain Users enroll) detected by both accounts as review pattern ESC15 (Warning, Inferred: the CA update level is a condition); this script removed the broad Enroll and the finding was gone.

```powershell
<#
Fix: a certificate template gives Enroll, AutoEnroll or a write right to a broad group (Everyone, Users, Authenticated Users, Domain Users,
Domain Computers), which together with the template's other settings forms an escalation pattern (ESC1, ESC2, ESC3, ESC9, ESC13, ESC15:
broad Enroll; ESC4: broad write) (fix script RP-14).
Run on a domain-joined computer as an Enterprise Admin (or an account with write rights on the template's security), in Windows PowerShell 5.1.
Example: .\Fix-TemplateBroadRights.ps1 -TemplateName ExampleWebServerCopy

Why the fault happens: a template is duplicated from one meant for everybody, or a broad group is added "for testing" and never removed;
the dangerous part is the combination with a setting such as "supply in the request", Any Purpose, the Certificate Request Agent EKU,
no security extension or an issuance policy linked to a group.
Why the fix works: without the broad group, only the accounts that really need the certificate may enroll (or change the template), so the
pattern no longer applies to every user. Add the right narrow group first if real users depend on the template.
Safety: a broad WRITE right is always removed (nobody needs it). A broad ENROLL right is removed only when the template also has one of the
dangerous settings above and neither manager approval nor an authorised signature is required: templates meant for everybody (such as
the built-in User or Computer templates) are left alone.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: write back the saved security: $o = [ADSI]'LDAP://<template DN>'; $o.ObjectSecurity.SetSecurityDescriptorSddlForm((Get-Content
'<backup folder>\<template>-dacl-before.sddl.txt'), 'Access'); $o.CommitChanges() (only for a test).
#>
[CmdletBinding()]
param(
    # The template's name (cn, as in the finding; not the display name with spaces), for example ExampleWebServerCopy.
    [Parameter(Mandatory = $true)][string]$TemplateName,
    # Folder for the backup of the template's access rules (SDDL) (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-14-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
$dn = 'CN={0},CN=Certificate Templates,{1}' -f $TemplateName, $pks
if (-not [ADSI]::Exists('LDAP://' + $dn)) { Exit-Result 1 ('Result: not fixed - template {0} not found (use the template name, not the display name). Nothing was changed.' -f $TemplateName) }
$o = [ADSI]('LDAP://' + $dn)
$broad = { param([string]$s) ($s -eq 'S-1-1-0' -or $s -eq 'S-1-5-11' -or $s -eq 'S-1-5-32-545' -or $s -match '^S-1-5-21-\d+-\d+-\d+-(513|515)$') }
$enroll = [guid]'0e10c968-78fb-11d2-90d4-00c04f79dc55'; $auto = [guid]'a05b8cc2-17bc-4802-a710-e7c15ab866a2'
# Rights by raw bit: control access 0x100 (Enroll/AutoEnroll with their GUID or none), WriteProperty 0x20, WriteDacl 0x40000,
# WriteOwner 0x80000, full control (all of 0xF01FF). The .NET names GenericAll / GenericWrite also contain read bits, so they are not used.
function Get-BroadRule($sec, [string]$kind) {
    @($sec.GetAccessRules($true, $false, [Security.Principal.SecurityIdentifier]) | Where-Object {
            $m = [int]$_.ActiveDirectoryRights
            $_.AccessControlType -eq 'Allow' -and (& $broad $_.IdentityReference.Value) -and $(if ($kind -eq 'Write') {
                    (($m -band 0xC0000) -ne 0) -or ((($m -band 0x20) -ne 0) -and $_.ObjectType -ne $enroll -and $_.ObjectType -ne $auto) -or (($m -band 0xF01FF) -eq 0xF01FF)
                } else { (($m -band 0x100) -ne 0) -and ($_.ObjectType -eq $enroll -or $_.ObjectType -eq $auto -or $_.ObjectType -eq [guid]::Empty) }) })
}
# The template settings that make broad enrollment dangerous (the same conditions the health check uses).
function Get-Danger($t) {
    $p = $t.Properties
    $eku = @($p['msPKI-Certificate-Application-Policy'] | ForEach-Object { [string]$_ }); if ($eku.Count -eq 0) { $eku = @($p['pKIExtendedKeyUsage'] | ForEach-Object { [string]$_ }) }
    $nf = [int64]([string]$p['msPKI-Certificate-Name-Flag'].Value); $ef = [int64]([string]$p['msPKI-Enrollment-Flag'].Value)
    $ra = [int]([string]$p['msPKI-RA-Signature'].Value); $schema = [int]([string]$p['msPKI-Template-Schema-Version'].Value)
    $clientAuth = ($eku.Count -eq 0) -or (@($eku | Where-Object { @('1.3.6.1.5.5.7.3.2', '1.3.6.1.5.2.3.4', '1.3.6.1.4.1.311.20.2.2', '2.5.29.37.0') -contains $_ }).Count -gt 0)
    $open = (($ef -band 0x2) -eq 0) -and $ra -eq 0
    $d = @()
    if ($open -and (($nf -band 0x1) -ne 0 -or ($nf -band 0x10000) -ne 0) -and $clientAuth) { $d += 'ESC1: the requester supplies the name and the certificate can sign in' }
    if ($open -and ($eku.Count -eq 0 -or $eku -contains '2.5.29.37.0')) { $d += 'ESC2: any purpose or no EKU' }
    if ($open -and $eku -contains '1.3.6.1.4.1.311.20.2.1') { $d += 'ESC3: Certificate Request Agent' }
    if ((($ef -band 0x80000) -ne 0) -and $clientAuth) { $d += 'ESC9: no security extension and the certificate can sign in' }
    if ($open -and $schema -eq 1 -and ($nf -band 0x1) -ne 0) { $d += 'ESC15: schema version 1 and the requester supplies the subject' }
    foreach ($pol in @($p['msPKI-Certificate-Policy'] | ForEach-Object { [string]$_ })) {
        $s = New-Object System.DirectoryServices.DirectorySearcher([ADSI]('LDAP://CN=OID,{0}' -f $pks), ('(&(msPKI-Cert-Template-OID={0})(msDS-OIDToGroupLink=*))' -f $pol))
        if ($s.FindOne()) { $d += ('ESC13: issuance policy {0} is linked to a group' -f $pol) }
    }
    return $d
}
# 1. Precheck (read-only).
$sec = $o.ObjectSecurity
$write = @(Get-BroadRule $sec 'Write')
$enrollRules = @(Get-BroadRule $sec 'Enroll')
$danger = @(Get-Danger $o)
$name = { param($r) '{0} {1}' -f $(try { $r.IdentityReference.Translate([Security.Principal.NTAccount]).Value } catch { $r.IdentityReference.Value }), $r.ActiveDirectoryRights }
Write-Output ('Before: broad write grant(s): {0}; broad enroll grant(s): {1}; dangerous settings: {2}' -f $write.Count, $enrollRules.Count, $(if ($danger) { $danger -join '; ' } else { 'none' }))
$remove = @($write)
if ($danger.Count -gt 0) { $remove += @($enrollRules | Where-Object { $write -notcontains $_ }) }
elseif ($enrollRules.Count -gt 0) { Write-Output 'The broad enroll grant(s) stay: the template has none of the dangerous settings (manager approval or a signature is required, or it is meant for everybody).' }
if ($remove.Count -eq 0) { Exit-Result 0 'Result: nothing to do - no broad group may write to this template, and broad enrollment is not dangerous here.' }
Write-Output ('To remove: {0}' -f (@($remove | ForEach-Object { & $name $_ }) -join '; '))
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$bf = Join-Path $BackupPath ('{0}-dacl-before.sddl.txt' -f $TemplateName)
$sec.GetSecurityDescriptorSddlForm('Access') | Out-File $bf
if (-not (Test-Path $bf)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change: remove exactly those grants.
$changed = $true
foreach ($r in $remove) { [void]$sec.RemoveAccessRuleSpecific($r) }
$o.ObjectSecurity = $sec
$o.CommitChanges()
# 4. Verify.
$sec2 = ([ADSI]('LDAP://' + $dn)).ObjectSecurity
$leftW = @(Get-BroadRule $sec2 'Write'); $leftE = @(Get-BroadRule $sec2 'Enroll')
Write-Output ('After: broad write grant(s) left: {0}; broad enroll grant(s) left: {1}' -f $leftW.Count, $leftE.Count)
if ($leftW.Count -gt 0 -or ($danger.Count -gt 0 -and $leftE.Count -gt 0)) { Exit-Result 2 ('Result: stopped partway - some broad grants are still there. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} broad grant(s) removed from {1}. Give the accounts that need this template their own group if they lost access.' -f $remove.Count, $TemplateName)
```

### RP-15: Start the NDES (SCEP) application pool or web site (`Fix-NdesAppPool.ps1`)
- Offered by the product: no, under revision: FIX-8 (owner decisions D32 and D33): the script text changed (the backup goes to %ProgramData%\MSPKI-HealthCheck\Backups under a folder for Administrators and SYSTEM only, parameter -BackupPath); offerable again only after a passed live cycle of this build in FIX-8.
- Repairs (cause):  `ndes-pool-stopped`; class Repair
- Applies to:        `SERVICE_FAILING`, category `NDES`, message like "*503*"; or topic `NDES_UNREACHABLE`.
- Where to run:      On the NDES server named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the NDES server.
- Why it happens:    The pool was stopped by hand, or IIS stopped it after repeated failures (rapid-fail protection), for example after the service account's password changed or it lost its rights. The site can be stopped by hand or by a port conflict.
- Why the fix works: Starting the pool (and the site) lets IIS load the NDES handler again; if the pool stops again at once, its identity or rights are the cause (System log, source WAS).
- Safety:            The script only starts what is stopped; it changes no setting and stops when the pool or site does not exist.
- Parameters:        `-PoolName` (optional; default `'SCEP'`): The IIS application pool that runs NDES (SCEP is the name NDES setup gives it). · `-SiteName` (optional; default `'Default Web Site'`): The IIS web site that hosts /certsrv/mscep. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-15-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups). · `-TimeoutSeconds` (optional; default `20`): Time limit in seconds for the local SCEP test request.
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that pool and site run and that GetCACaps answers HTTP 200 locally. Then run the health check: the NDES Fail (HTTP 503) or the Warning "SCEP is not reachable on this NDES server" is gone.
- How to undo:       Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test).
- Risk:              Low: it only starts what is stopped and changes no setting.
- Restart impact:    None: the pool or site was not running; starting it took about 4 to 8 seconds in the lab.
- Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (Stop-WebAppPool SCEP (the same action as the inject), then the script again; the stopped-site variant fixed by the same script)
- Earlier sessions:
  - Proven in lab (NIGHT-1, 2026-11-30): inject (SCEP pool stopped; in a second scenario the web site stopped) on `ndes01` · detect (pool: both accounts, `SERVICE_FAILING` 503, first cause wrong N1-15; site: only an Information, N1-16) · fix · verify (GetCACaps 200, both runs equal the baseline) · rollback = the inject
  - FIX-2 (2026-11-30, web site stopped re-injected): both accounts now get a Warning that says first "SCEP is not reachable on this NDES server", with the TCP attempts, topic NDES_UNREACHABLE (first cause: web site or IIS stopped, "Most common": nothing in the run separates the causes). Fixed by this script.

```powershell
<#
Fix: the NDES (SCEP) application pool or the web site that hosts it is stopped, so SCEP clients (Intune, MDM, network devices) get HTTP 503
or no answer from /certsrv/mscep/mscep.dll (fix script RP-15).
Run ON THE NDES SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-NdesAppPool.ps1   (defaults: pool SCEP, site Default Web Site)

Why the fault happens: the pool was stopped by hand, or IIS stopped it after repeated failures (rapid-fail protection), for example after
the service account's password changed or it lost its rights. The site can be stopped by hand or by a port conflict.
Why the fix works: starting the pool (and the site) lets IIS load the NDES handler again; if the pool stops again at once, its identity
or rights are the cause (System log, source WAS).
Safety: the script only starts what is stopped; it changes no setting and stops when the pool or site does not exist.
A pool or site that is still starting or stopping is given 60 seconds to settle; if it does not, nothing is changed. After a start the
script waits up to 60 seconds for both to be Started.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in
the backup folder the script printed).
Undo: Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test).
#>
[CmdletBinding()]
param(
    # The IIS application pool that runs NDES (SCEP is the name NDES setup gives it).
    [string]$PoolName = 'SCEP',
    # The IIS web site that hosts /certsrv/mscep.
    [string]$SiteName = 'Default Web Site',
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-15-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for the local SCEP test request.
    [int]$TimeoutSeconds = 20
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line and ends the script with its exit code; an unexpected error is reported the same way.
$changed = $false
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
Import-Module WebAdministration
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
function Get-IisState([string]$Kind) {
    try { if ($Kind -eq 'pool') { return [string](Get-WebAppPoolState -Name $PoolName).Value }; return [string](Get-WebsiteState -Name $SiteName).Value }
    catch { return 'Unknown' }
}
# Reads the state every 2 seconds, for up to 60 seconds, until it is one of the wanted ones; returns the last state read.
function Wait-IisState([string]$Kind, [string[]]$Wanted) {
    $now = Get-IisState $Kind
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-IisState $Kind }
    return $now
}
$caps = 'http://localhost/certsrv/mscep/mscep.dll/pkiclient.exe?operation=GetCACaps'
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\AppPools\{0}' -f $PoolName))) { Exit-Result 1 ('Result: not fixed - no application pool {0} on this server: run the script on the NDES server, or give -PoolName. Nothing was changed.' -f $PoolName) }
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { Exit-Result 1 ('Result: not fixed - no web site {0} on this server: give -SiteName. Nothing was changed.' -f $SiteName) }
$settled = @('Started', 'Stopped')
$pool = Wait-IisState 'pool' $settled
if ($settled -notcontains $pool) { Exit-Result 1 ('Result: not fixed - the application pool {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $PoolName, $pool) }
$site = Wait-IisState 'site' $settled
if ($settled -notcontains $site) { Exit-Result 1 ('Result: not fixed - the web site {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $SiteName, $site) }
$first = Get-UrlStatus $caps
Write-Output ('Before: pool {0} {1}; site {2} {3}; GetCACaps {4}' -f $PoolName, $pool, $SiteName, $site, $(if ($first -lt 0) { 'no answer' } else { 'HTTP {0}' -f $first }))
if ($pool -eq 'Started' -and $site -eq 'Started') { Exit-Result 0 'Result: nothing to do - pool and site are running (if SCEP still fails, the cause is elsewhere: its CA, the RA certificates, the service account).' }
# 2. Backup (a record of the state; no setting is changed).
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
('Pool {0}={1}; Site {2}={3}' -f $PoolName, $pool, $SiteName, $site) | Out-File (Join-Path $BackupPath 'state-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'state-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change.
# A start that IIS refuses is not shown as an error: the states read below say what happened.
if ($site -ne 'Started') { $changed = $true; try { Start-Website -Name $SiteName } catch { Write-Output 'IIS did not accept the start of the web site.' } }
if ($pool -ne 'Started') { $changed = $true; try { Start-WebAppPool -Name $PoolName } catch { Write-Output 'IIS did not accept the start of the application pool.' } }
# 4. Verify: both started, and SCEP answers GetCACaps locally.
$site = Wait-IisState 'site' @('Started')
$pool = Wait-IisState 'pool' @('Started')
if ($site -ne 'Started' -or $pool -ne 'Started') { Exit-Result 2 ('Result: stopped partway - after waiting 60 seconds the web site is {0} and the application pool is {1}: check the System log (source WAS), the pool''s identity and, for the site, a port conflict. The state before the change is in {2}.' -f $site, $pool, $BackupPath) }
Start-Sleep -Seconds 3
$code = Get-UrlStatus $caps
$answer = $(if ($code -lt 0) { 'no answer' } else { 'HTTP {0}' -f $code })
Write-Output ('After: pool {0}; site {1}; GetCACaps {2}' -f (Get-IisState 'pool'), (Get-IisState 'site'), $answer)
if ($code -ne 200) { Exit-Result 2 ('Result: stopped partway - the pool and site were started, but the SCEP test request on this server did not succeed: if the pool stopped again, check its identity and the System log (source WAS). The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - NDES answers SCEP requests again.'
```

### RP-16: Web Enrollment: require HTTPS with Extended Protection (ESC8) (`Fix-WebEnrollmentRequireSsl.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`web-enrollment-windows-signin-http`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `web-enrollment-windows-signin-http`; class Repair
- Applies to:        `CONFIG_RISK`, category `WebEnrollment`, topic `ESC8`.
- Where to run:      On the Web Enrollment host named in the finding (often the CA host), in an elevated Windows PowerShell 5.1 window. HTTPS with a trusted certificate must already work there. Run it on the server that the health check named.
- Rights needed:     Local administrator on that host.
- Why it happens:    "Require SSL" was cleared on /certsrv (often because HTTPS was broken), so the site answers with a Windows sign-in challenge over HTTP; Extended Protection is off unless someone turned it on.
- Why the fix works: With "Require SSL" IIS answers HTTP with 403.4 before any sign-in, and the script sets Extended Protection to Required for Windows Authentication on /CertSrv, which binds the sign-in to the TLS channel so a relayed sign-in is refused. That is Microsoft's guidance (KB5005413): HTTPS with Extended Protection, or removing Web Enrollment if nobody uses it.
- Safety:            The script acts only on /CertSrv of the site named, changes nothing when SSL is required and Extended Protection is Required already, and refuses in a window that is not elevated, when the site has no /CertSrv folder (Web Enrollment is not on this server), has no https binding, or HTTPS does not answer on this host (requiring SSL then would only make Web Enrollment unusable). Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway. Security tools: it runs appcmd.exe to change IIS settings on a CA host; that is expected.
- Parameters:        `-SiteName` (optional; default `'Default Web Site'`): The IIS web site that hosts /CertSrv. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-16-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the copy of the IIS configuration and the record of the old settings (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups). · `-TimeoutSeconds` (optional; default `15`): Time limit in seconds for each local test request.
- How to verify:     The script ends with "Result: fixed" only after it has read both settings back and HTTP /certsrv/ answers 403 with no sign-in offered while HTTPS still answers; a second run says "Result: nothing to do". Then run the health check: the Warning "offers Windows sign-in ... over plain HTTP: an NTLM relay target (ESC8)" is gone.
- How to undo:       Run the line the script printed after "Undo:". It sets "Require SSL" and Extended Protection on /CertSrv back to the values they had before, without reloading the rest of IIS. The IIS configuration as it was before the change is copied in the backup folder (applicationHost.config), for reference.
- Risk:              Medium: people and tools that use Web Enrollment over plain HTTP, or a client that cannot send Extended Protection (channel binding), can no longer sign in there; the script refuses when HTTPS does not answer.
- Restart impact:    None: IIS applies both settings to /CertSrv by itself within a few seconds; nothing restarts.
- Proven in lab (LAB-7): inject 2026-12-23 · detect 2026-12-23 (both accounts, Warning ESC8, Confirmed with the cause) · fix 2026-12-23 · verify 2026-12-23 · undo 2026-12-23 (from a window that is not elevated (a standard account, on another IIS server) it refused with exit code 1 before it read anything; fixed (exit 0, the IIS configuration hash-equal to the state before the fault); a second run said nothing to do (exit 0); the printed undo line gave the fault back hash-equal; fixed again (exit 0); final runs of both accounts equal to the baseline)
- Earlier sessions:
  - Proven in lab (FIX-4B): inject 2026-12-14 · detect 2026-12-14 (Warning `CONFIG_RISK`, topic `ESC8`, Confirmed with the cause, both accounts) · fix 2026-12-14 · verify 2026-12-14 · undo 2026-12-14 (refused with exit code 1 and nothing changed on a server without /CertSrv; the printed undo line run (appcmd sslFlags and EPA back to None, the injected state exactly), the fault back, then the script again (exit 0); a second run said nothing to do (exit 0); the IIS configuration hash-equal to the one before the fault; final runs of both accounts equal to the baseline; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-13): inject 2026-12-09 · detect 2026-12-09 (Warning `CONFIG_RISK`, topic `ESC8`, Confirmed with the cause (administrator and normal user; the FIX-12 build the same)) · fix 2026-12-09 · verify 2026-12-09 · undo 2026-12-09 (the printed undo line run (appcmd sslFlags and EPA back to None), the fault back, then the script again (exit 0); a second run said nothing to do (exit 0); backup only in its folder under %ProgramData% (a copy of applicationHost.config and the settings before) for Administrators and SYSTEM only; nothing new in IIS's own backup store after any run)
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run (appcmd sslFlags and EPA back to None), the fault back, then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; refused: a site without /CertSrv, a second run)
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 (Warning `CONFIG_RISK`, topic `ESC8` (administrator and normal user)) · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (appcmd restore backup of the backup the script made: sslFlags None again; the script again)
  - Proven in lab (NIGHT-1, 2026-11-30): inject ("Require SSL" cleared on /certsrv of `root-ca01`) · detect (both accounts, ESC8 `CONFIG_RISK`) · fix · verify (HTTP 403 with no sign-in offered; both runs equal the baseline) · rollback = the inject. The verify step first ran before IIS had applied the change; a 5-second wait was added and the amended script was run again against the same inject

```powershell
<#
Fix: Web Enrollment (/certsrv) accepts Windows sign-in (NTLM or Negotiate) over plain HTTP (the "ESC8" pattern): an attacker who makes a
computer or a domain controller authenticate to it can relay that sign-in and enroll a certificate as that account (fix script RP-16).
Run ON THE WEB ENROLLMENT HOST (often the CA host) in an elevated Windows PowerShell 5.1 window, as a local administrator. A working HTTPS
binding with a trusted certificate must exist first.
Example: .\Fix-WebEnrollmentRequireSsl.ps1

Why the fault happens: "Require SSL" was cleared on /certsrv (often because HTTPS was broken), so the site answers with a Windows sign-in
challenge over HTTP; Extended Protection is off unless someone turned it on.
Why the fix works: with "Require SSL" IIS answers HTTP with 403.4 before any sign-in, and Extended Protection (Required) on Windows
Authentication binds the sign-in to the TLS channel, so a relayed sign-in is refused. Microsoft's guidance (KB5005413) is HTTPS with
Extended Protection, or removing Web Enrollment if nobody uses it.
Safety: only /CertSrv of the site named; nothing changes when both settings are right already; refused when the site has no /CertSrv folder
(Web Enrollment is not on this server), when it has no https binding, or when HTTPS does not answer on this host (requiring SSL then would
only make Web Enrollment unusable).
Security tools: the script runs appcmd.exe to change IIS settings on a CA host; that is expected.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-16-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the IIS configuration (applicationHost.config) and the two old values; nothing is written to IIS's own backup store.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed holds
the IIS configuration before the change, and the printed undo line sets both settings back).
Undo: the script prints the exact command at the end ("Undo: ..."): it sets both settings back to the values they had before.
#>
[CmdletBinding()]
param(
    # The IIS web site that hosts /CertSrv.
    [string]$SiteName = 'Default Web Site',
    # Folder for the copy of the IIS configuration and the record of the old settings (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-16-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each local test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# IIS answers only an elevated window: without that nothing can be read, and "not there" would be a guess.
function Test-Elevated { (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
if (-not (Test-Elevated)) { Exit-Result 1 'Result: not fixed - this window is not elevated, so the settings of IIS cannot be read or changed. Open Windows PowerShell with "Run as administrator" and run the script again. Nothing was changed.' }
$ac = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $ac)) { Exit-Result 1 'Result: not fixed - IIS (appcmd.exe) is not on this computer: run the script on the Web Enrollment host. Nothing was changed.' }
$loc = '{0}/CertSrv' -f $SiteName
$win = 'system.webServer/security/authentication/windowsAuthentication'
$fqdn = [Net.Dns]::GetHostEntry($env:COMPUTERNAME).HostName
function Get-Answer([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $o = @{ Code = [int]$resp.StatusCode; Auth = [string]$resp.Headers['WWW-Authenticate'] }; $resp.Close(); return $o }
    catch [Net.WebException] { if ($_.Exception.Response) { $x = $_.Exception.Response; return @{ Code = [int]$x.StatusCode; Auth = [string]$x.Headers['WWW-Authenticate'] } } return @{ Code = -1; Auth = '' } }
}
function Get-Ssl { $v = [string](& $ac list config $loc /section:access /text:sslFlags); if ($LASTEXITCODE -ne 0) { return $null }; if (-not $v.Trim()) { return 'None' }; return $v.Trim() }
function Get-Epa {
    $x = [xml]((& $ac list config $loc /section:$win /config:* /xml) -join "`n")
    $n = $x.SelectSingleNode('//extendedProtection')
    if ($null -eq $n -or -not $n.GetAttribute('tokenChecking')) { return 'None' }
    return $n.GetAttribute('tokenChecking')
}
function Get-Literal([string]$s) { "'" + $s.Replace("'", "''") + "'" }
# 1. Precheck (read-only): /CertSrv exists; its two settings; the site has an https binding and HTTPS answers here; what is not right yet.
# The whole list of IIS folders is read: asked for one folder by its name, appcmd answers for the site's root when that folder does not exist.
$folders = @(& $ac list vdir /text:vdir.name | ForEach-Object { ([string]$_).TrimEnd('/') })
if ($folders -notcontains $loc) { Exit-Result 1 ('Result: not fixed - the web site {0} on this server has no /CertSrv folder: Web Enrollment is not installed here. Run the script on the server that the health check named. Nothing was changed.' -f $SiteName) }
$ssl = Get-Ssl
if ($null -eq $ssl) { Exit-Result 1 ('Result: not fixed - the settings of {0} could not be read. Nothing was changed.' -f $loc) }
$epa = Get-Epa
Write-Output ('Before: {0}: sslFlags {1}; Extended Protection {2}; http://{3}/certsrv/ answers {4}' -f $loc, $ssl, $epa, $fqdn, (Get-Answer ('http://{0}/certsrv/' -f $fqdn)).Code)
$needSsl = ($ssl -notmatch '\bSsl\b')
$needEpa = ($epa -ne 'Require')
if (-not $needSsl -and -not $needEpa) { Exit-Result 0 'Result: nothing to do - SSL is required and Extended Protection is Required on /CertSrv.' }
if ([string](& $ac list site $SiteName /text:bindings) -notmatch 'https/') { Exit-Result 1 ('Result: not fixed - the site {0} has no https binding: add HTTPS with a trusted certificate first. Nothing was changed.' -f $SiteName) }
$https = Get-Answer ('https://{0}/certsrv/' -f $fqdn)
if ($https.Code -lt 0) { Exit-Result 1 'Result: not fixed - HTTPS does not answer on this host with a trusted certificate: repair the HTTPS binding first (requiring SSL now would make Web Enrollment unusable). Nothing was changed.' }
# 2. Backup: a copy of the IIS configuration and the two old values, in the backup folder.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -LiteralPath (Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config') -Destination $BackupPath
('sslFlags={0}' -f $ssl), ('extendedProtection.tokenChecking={0}' -f $epa) | Out-File (Join-Path $BackupPath 'webenroll-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'webenroll-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = ('Undo: & {0} set config {1} /section:access /sslFlags:"{2}" /commit:apphost; & {0} set config {1} -section:{3} /extendedProtection.tokenChecking:"{4}" /commit:apphost' -f (Get-Literal $ac), (Get-Literal $loc), $ssl, $win, $epa)
# 3. Change: Require SSL and Extended Protection (Required) on /CertSrv only.
$changed = $true
if ($needSsl) { & $ac set config $loc /section:access /sslFlags:"Ssl, Ssl128" /commit:apphost | Out-Null; if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - IIS did not accept "Require SSL" on {0}. Put the old values back with the undo line below; the IIS configuration as it was is in {1}.' -f $loc, $BackupPath) } }
if ($needEpa) { & $ac set config $loc -section:$win /extendedProtection.tokenChecking:"Require" /commit:apphost | Out-Null; if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - IIS did not accept Extended Protection (Required) on {0}. Put the old values back with the undo line below; the IIS configuration as it was is in {1}.' -f $loc, $BackupPath) } }
# 4. Verify: both settings read back; HTTP answers 403 without a sign-in challenge; HTTPS still answers.
Start-Sleep -Seconds 5
$h = Get-Answer ('http://{0}/certsrv/' -f $fqdn); $s = Get-Answer ('https://{0}/certsrv/' -f $fqdn)
$ssl2 = Get-Ssl; $epa2 = Get-Epa
Write-Output ('After: sslFlags {0}; Extended Protection {1}; HTTP /certsrv/ answers {2}, sign-in offered over HTTP: {3}; HTTPS /certsrv/ answers {4}' -f $ssl2, $epa2, $h.Code, $(if ($h.Auth) { $h.Auth } else { 'none' }), $s.Code)
if ($ssl2 -notmatch '\bSsl\b' -or $epa2 -ne 'Require' -or $h.Auth -or $h.Code -ne 403 -or $s.Code -lt 0) { Exit-Result 2 ('Result: stopped partway - HTTP answers {0}{1}, HTTPS {2}; settings {3} / {4}. Put the old values back with the undo line below; the IIS configuration as it was is in {5}.' -f $h.Code, $(if ($h.Auth) { ' with a sign-in challenge' } else { '' }), $s.Code, $ssl2, $epa2, $BackupPath) }
Exit-Result 0 'Result: fixed - Web Enrollment no longer accepts a Windows sign-in over plain HTTP, and over HTTPS the sign-in is bound to the TLS channel.'
```

### RP-17: Publish templates that a service depends on (for example the NDES RA templates) (`Fix-PublishTemplates.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`service-template-unpublished`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `service-template-unpublished`; class Repair
- Applies to:        `NOT_CONFIGURED`, topic `NDES_RA_TEMPLATE_UNPUBLISHED`; or `NOT_CONFIGURED`, topic `NDES_TEMPLATE_UNPUBLISHED`.
- Where to run:      On any domain-joined computer, in Windows PowerShell 5.1. The template names are in the finding; choose the CA that the service uses.
- Rights needed:     Enterprise Admins (or write rights on the CA's Enrollment Services object).
- Why it happens:    A template cleanup removed them from the CA's list ("nobody enrolls for these") while the NDES server still holds RA certificates from them; it keeps working until those certificates expire, then stops.
- Why the fix works: Adding the names back to the CA's list (certificateTemplates on its Enrollment Services object; the same as "Certificate Template to Issue" in the CA console) lets the CA issue them again; the CA reloads its list within minutes.
- Safety:            The script adds only names whose template object exists, and only names that are missing; it removes nothing. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-CaName` (required): The CA's name (the Enrollment Services object's name), from the finding, for example Example-Sub-CA. · `-TemplateName` (required): The template names (cn, not display names) to publish, from the finding; several may be given, separated by commas. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-17-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the CA's template list (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads the CA's list: every named template is there and nothing else changed. Then run the health check: the Warning "Templates with the NDES RA purpose exist ... but no Enterprise CA publishes them" is gone.
- How to undo:       Remove the added names again (CA console: Certificate Templates > Delete; only for a test).
- Risk:              Medium: the CA can issue these templates again; check their enroll rights first (an enrollment agent template must never be open to a broad group).
- Restart impact:    None: no service restarts; the CA reloads its list within minutes.
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Fail NOT_CONFIGURED, Confirmed, administrator account, old and new build (reading the NDES configuration needs local Administrators on the NDES host)) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (the added name removed again (the same action as the inject), the fault back; refused with exit code 1, no backup and nothing changed for an unknown CA and an unknown template; fixed (exit 0); fixed again (exit 0); a second run said nothing to do (exit 0); the list equal to the copy taken before; the CA reloaded its own list within about two minutes (a reading taken before that showed the expected AD-versus-CA difference); final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (LAB-5): inject 2026-12-06 · detect 2026-12-06 (Fail NOT_CONFIGURED Confirmed on the NDES host (administrator: the template names read from its registry; the CA's list read from AD), cause service-template-unpublished stamped, RP-17 offered with both values filled from the finding; a normal user gets "needs rights" (no WinRM)) · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the added name removed again from the CA's list (the same action as the inject), then the script again; a second run said nothing to do; the CA reloaded its list; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-4): inject 2026-11-30 · detect 2026-11-30 · fix 2026-11-30 · verify 2026-11-30 · undo 2026-11-30 (the four names removed again (the same action as the inject), then the script again)
  - Proven in lab (NIGHT-1, 2026-11-30): inject (the four NDES RA templates removed from `Example-Sub-CA`'s list) · detect (both accounts, but only an Information and the NDES server disappears: N1-17) · fix · verify (list equal to the saved one; both runs equal the baseline) · rollback = the inject
  - FIX-2 (2026-11-30, re-inject): detected by both accounts as a Warning that names the NDES server ("expected but missing"); the NDES server and its pass stay in the run (N1-17 fixed). Fixed by this script; restore equal to the baseline.

```powershell
<#
Fix: templates that a service depends on (for example the NDES registration-authority templates: Exchange Enrollment Agent (Offline
request) and CEP Encryption, or their copies) are not published on the CA that serves it, so the service cannot renew its certificates
(fix script RP-17).
Run on a domain-joined computer as an Enterprise Admin (or with write rights on the CA's Enrollment Services object), in Windows PowerShell 5.1.
Example: .\Fix-PublishTemplates.ps1 -CaName Example-Sub-CA -TemplateName Example-NDES-01,Example-NDES-02

Why the fault happens: a template cleanup removed them from the CA's list ("nobody enrolls for these") while the NDES server still holds
RA certificates from them; it keeps working until those certificates expire, then stops.
Why the fix works: adding the names back to the CA's list (certificateTemplates on its Enrollment Services object; the same as "Certificate
Template to Issue" in the CA console) lets the CA issue them again; the CA reloads its list within minutes.
Safety: the script adds only names whose template object exists, and only names that are missing; it removes nothing.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the CA's template list before the
change is in the printed backup folder).
Undo: remove the added names again in the CA console (Certificate Templates > Delete), or from certificateTemplates (only for a test).
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name), from the finding, for example Example-Sub-CA.
    [Parameter(Mandatory = $true)][string]$CaName,
    # The template names (cn, not display names) to publish, from the finding; several may be given, separated by commas.
    [Parameter(Mandatory = $true)][string[]]$TemplateName,
    # Folder for the backup of the CA's template list (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-17-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$TemplateName = @($TemplateName | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$esDn = 'CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,{1}' -f $CaName, $cfg
# 1. Precheck (read-only): the CA object exists; each template object exists; which names are missing from the list.
if (-not [ADSI]::Exists('LDAP://' + $esDn)) { Exit-Result 1 ('Result: not fixed - no Enterprise CA named {0}. Nothing was changed.' -f $CaName) }
$es = [ADSI]('LDAP://' + $esDn)
$list = @($es.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
foreach ($t in $TemplateName) { if (-not [ADSI]::Exists(('LDAP://CN={0},CN=Certificate Templates,CN=Public Key Services,CN=Services,{1}' -f $t, $cfg))) { Exit-Result 1 ('Result: not fixed - no template object {0} (use the template name, not the display name). Nothing was changed.' -f $t) } }
$missing = @($TemplateName | Where-Object { $list -notcontains $_ })
Write-Output ('Before: {0} lists {1} template(s); to publish: {2}' -f $CaName, $list.Count, $(if ($missing.Count) { $missing -join ', ' } else { 'none' }))
if ($missing.Count -eq 0) { Exit-Result 0 'Result: nothing to do - every named template is already published.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$list | Out-File (Join-Path $BackupPath 'certificateTemplates-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'certificateTemplates-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change.
$changed = $true
foreach ($t in $missing) { [void]$es.Properties['certificateTemplates'].Add($t) }
$es.CommitChanges()
# 4. Verify.
$now = @(([ADSI]('LDAP://' + $esDn)).Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
$still = @($TemplateName | Where-Object { $now -notcontains $_ })
Write-Output ('After: {0} lists {1} template(s); still missing: {2}' -f $CaName, $now.Count, $(if ($still.Count) { $still -join ', ' } else { 'none' }))
if ($still.Count -gt 0 -or @($list | Where-Object { $now -notcontains $_ }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - the list is not as expected: restore it from {0} and check it by hand.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} publishes {1} again; the CA reloads its list within minutes.' -f $CaName, ($missing -join ', '))
```

### RP-18: Start the Online Responder service (`Fix-OcspService.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ocsp-service-stopped`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ocsp-service-stopped`; class Repair
- Applies to:        `HTTP_500`, category `OCSP`, topic `OCSP_ERROR_STATUS`; or `SERVICE_FAILING`, category `OCSP`, topic `OCSP_ERROR_STATUS`.
- Where to run:      On the OCSP host named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the OCSP host.
- Why it happens:    The Online Responder runs as the Windows service OCSPSvc behind the IIS application /ocsp. When the service is stopped (maintenance, a failed update, a manual stop), IIS still accepts the connection but the /ocsp application cannot get an answer from the service, so every OCSP request fails (HTTP 500 or an empty answer).
- Why the fix works: Starting the service lets the ISAPI extension hand requests to the responder again; the service reloads its revocation configurations at start.
- Safety:            The script changes nothing when the service runs, waits up to 30 seconds for a service that is starting or stopping, and refuses a service that is DISABLED or PAUSED (a responder switched off on purpose). It changes no setting. Every path ends with a Result line. Security tools: it starts a service on a PKI server; that is expected. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-18-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the record of the service state before the change. Delete it when no longer needed (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after it has checked that OCSPSvc runs and that every revocation configuration reports error code 0; a second run says "Result: nothing to do". Then run the health check as an administrator: the Fail "returns an error to a valid OCSP request" is gone.
- How to undo:       Run the line the script printed after "Undo:" (Stop-Service OCSPSvc), only if the responder must be off on purpose.
- Risk:              Low: it starts a stopped service and changes no setting; a disabled service is refused.
- Restart impact:    None: the service was not running; starting it took about 6 seconds in the lab.
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Fail SERVICE_FAILING with the confirmed cause in the administrator run, old and new build (a standard user sees the failures without the cause: reading the service needs rights)) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (on the legacy root CA host: refused with exit code 1 and nothing changed on a computer without the Online Responder; fixed (exit 0, every revocation configuration 0x0); the printed undo line run (exit 0, the service stopped, the configurations 0x80070648), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); the service Running and Automatic, every configuration 0x0; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run (Stop-Service OCSPSvc), the fault back, then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; refused: a host without the Online Responder, a second run)
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 (Fail `HTTP_500`, topic `OCSP_ERROR_STATUS` (administrator); Fail `SERVICE_FAILING`, topic `OCSP_ERROR_STATUS` (normal user)) · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (Stop-Service OCSPSvc (the same action as the inject), then the script again)
  - Proven in lab (FIX-2, 2026-11-30): inject (OCSPSvc stopped on `root-ca01` after the OCSP build) · not detected by the product (F2-01: a plain request answers 500 either way) · fix · verify (service Running, revocation configuration error code 0) · rollback = the inject · run twice (the second run proved the amended verification step).

```powershell
<#
Fix: the Online Responder service (OCSPSvc) is stopped on an OCSP host, so every OCSP request fails and clients fall back to CRLs
(slower, or failing where CRLs are not reachable) (fix script RP-18).
Run ON THE OCSP HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-OcspService.ps1

Why the fault happens: the Online Responder runs as the Windows service OCSPSvc behind the IIS application /ocsp. When the service is
stopped (maintenance, a failed update, a manual stop), IIS still accepts the connection but the /ocsp application cannot get an answer
from the service, so every OCSP request fails (HTTP 500 or an empty answer).
Why the fix works: starting the service lets the ISAPI extension hand requests to the responder again; the service reloads its
revocation configurations at start.
Safety: the script changes nothing when the service runs; it waits up to 30 seconds for a service that is starting or stopping; it refuses
a service that is DISABLED or PAUSED (a responder switched off on purpose); every path ends with a Result line.
Security tools: the script starts a service on a PKI server; that is expected.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the printed undo line stops the service
again).
Undo: the script prints the exact command at the end ("Undo: ..."); run it only if the responder must be off on purpose.
#>
[CmdletBinding()]
param(
    # Folder for the record of the service state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-18-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# 1. Precheck (read-only).
$s = Get-Service OCSPSvc -ErrorAction SilentlyContinue
if ($null -eq $s) { Exit-Result 1 'Result: not fixed - this computer has no Online Responder (OCSPSvc): run the script on the OCSP host named in the finding. Nothing was changed.' }
$start = (Get-CimInstance Win32_Service -Filter "Name='OCSPSvc'").StartMode
Write-Output ('Before: OCSPSvc {0}, start mode {1}' -f $s.Status, $start)
# A service that is starting or stopping is given 30 seconds to settle first (every path ends with a Result line).
if ([string]$s.Status -match 'Pending') {
    $deadline = (Get-Date).AddSeconds(30)
    do { Start-Sleep -Seconds 2; $s = Get-Service OCSPSvc } while ([string]$s.Status -match 'Pending' -and (Get-Date) -lt $deadline)
    Write-Output ('Settled: OCSPSvc {0}' -f $s.Status)
    if ([string]$s.Status -match 'Pending') { Exit-Result 1 ('Result: not fixed - OCSPSvc stays {0} after 30 seconds: see the Application log (source Microsoft-Windows-OnlineRevocationServices). Nothing was changed.' -f $s.Status) }
}
if ($s.Status -eq 'Running') { Exit-Result 0 'Result: nothing to do - the service already runs.' }
if ($s.Status -eq 'Paused') { Exit-Result 1 'Result: not fixed - OCSPSvc is PAUSED, which someone did on purpose: resume it with Resume-Service OCSPSvc if the responder must answer. Nothing was changed.' }
if ($start -eq 'Disabled') { Exit-Result 1 'Result: not fixed - OCSPSvc is DISABLED, which is usually on purpose. Nothing was changed; enable it yourself only if the responder must run.' }
# 2. Backup (a record of the state).
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
('Status={0}; StartMode={1}' -f $s.Status, $start) | Out-File (Join-Path $BackupPath 'ocspsvc-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'ocspsvc-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = 'Undo: Stop-Service -Name OCSPSvc'
# 3. Change.
$changed = $true
try { Start-Service OCSPSvc } catch { Exit-Result 2 ('Result: stopped partway - OCSPSvc could not be started ({0}): see the Application log (source Microsoft-Windows-OnlineRevocationServices).' -f $_.Exception.Message) }
$deadline = (Get-Date).AddSeconds(60)
do { Start-Sleep -Seconds 2 } while ((Get-Service OCSPSvc).Status -ne 'Running' -and (Get-Date) -lt $deadline)
Start-Sleep -Seconds 3
# 4. Verify.
# A bare GET of /ocsp/ answers 500 even when the responder works (it is not an OCSP request), so the check is the responder's own state:
# each revocation configuration must report error code 0.
$bad = 0
$states = @()
try {
    $a = New-Object -ComObject CertAdm.OCSPAdmin
    $a.GetConfiguration($env:COMPUTERNAME, $true)
    $states = @(foreach ($c in $a.OCSPCAConfigurationCollection) { if ([int64]$c.ErrorCode -ne 0) { $bad++ }; '{0}: error code 0x{1:x}' -f $c.Identifier, [int64]$c.ErrorCode })
}
catch { Exit-Result 2 ('Result: stopped partway - OCSPSvc is {0}, but its revocation configurations could not be read ({1}): open Online Responder Management to check them.' -f (Get-Service OCSPSvc).Status, $_.Exception.Message) }
Write-Output ('After: OCSPSvc {0}; revocation configurations: {1}' -f (Get-Service OCSPSvc).Status, ($states -join '; '))
if ((Get-Service OCSPSvc).Status -ne 'Running') { Exit-Result 2 ('Result: stopped partway - OCSPSvc did not start: see the Application log (source Microsoft-Windows-OnlineRevocationServices). The state before the change is in {0}.' -f $BackupPath) }
if ($bad -gt 0) { Exit-Result 2 ('Result: stopped partway - the service runs but {0} revocation configuration(s) report an error: open Online Responder Management for the reason.' -f $bad) }
Exit-Result 0 'Result: fixed - the Online Responder runs and every revocation configuration is healthy.'
```

### RP-19: Start the Online Responder's IIS application pool (`Fix-OcspAppPool.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ocsp-pool-stopped`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ocsp-pool-stopped`; class Repair
- Applies to:        `SERVICE_FAILING`, topic `OCSP_UNAVAILABLE`.
- Where to run:      On the OCSP host named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the OCSP host.
- Why it happens:    The responder's address (http://<host>/ocsp) is served by IIS from the application pool OCSPISAPIAppPool. When that pool is stopped (by hand, or by rapid-fail protection after repeated crashes) or the web site is stopped, the address answers HTTP 503 or does not answer at all, so no client gets an OCSP answer although the Online Responder service itself runs.
- Why the fix works: Starting the pool (and the site) makes IIS route /ocsp requests to the responder again.
- Safety:            The script only starts what is stopped and changes no setting. A pool or site that is still starting or stopping gets 60 seconds to settle; otherwise nothing is changed (this pool can take more than a minute to stop: then run the script again). Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-PoolName` (optional; default `'OCSPISAPIAppPool'`): The IIS application pool of the Online Responder (OCSPISAPIAppPool is the name setup gives it). · `-SiteName` (optional; default `'Default Web Site'`): The IIS web site that hosts /ocsp. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-19-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the copy of the IIS configuration and the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups). · `-TimeoutSeconds` (optional; default `15`): Time limit in seconds for the local test request.
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that pool and site run and that /ocsp/ no longer answers 503. Then run the health check: the OCSP findings "answers HTTP 503 (service unavailable)" are gone.
- How to undo:       Stop-WebAppPool OCSPISAPIAppPool (only for a test; the pool can take more than a minute to stop).
- Risk:              Low: it only starts what is stopped (it waits for a pool that is still stopping) and changes no setting.
- Restart impact:    None: the pool was not running; starting it took about 4 seconds in the lab.
- Proven in lab (FIX-13): inject 2026-12-09 · detect 2026-12-09 (3 Fails `SERVICE_FAILING` (HTTP 503 from HTTP.sys), Confirmed with the cause (administrator and normal user; the FIX-12 build the same)) · fix 2026-12-09 · verify 2026-12-09 · undo 2026-12-09 (Stop-WebAppPool (the HowToUndo, the same action as the inject; about 72 s to stop), then the script again (exit 0); a second run said nothing to do (exit 0); backup only in its folder under %ProgramData% (a copy of applicationHost.config and the state before) for Administrators and SYSTEM only; nothing new in IIS's own backup store after any run)
- Earlier sessions:
  - Proven in lab (FIX-11): inject 2026-12-07 · detect 2026-12-07 (3 Fails `SERVICE_FAILING` (HTTP 503 from HTTP.sys), Confirmed with the cause (administrator and normal user)) · fix 2026-12-07 · verify 2026-12-07 · undo 2026-12-07 (Stop-WebAppPool (the HowToUndo, the same action as the inject; about 72 s to stop), then the script again (exit code 0); a second run said nothing to do (exit 0); run while the pool was still stopping: after 60 s one "not fixed" sentence, nothing changed, exit code 1; backup folders under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (Stop-WebAppPool (the HowToUndo, the same action as the inject; about 72 s to stop), then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (Stop-WebAppPool (the same action as the inject; the pool needed about 72 s to stop), then the script again)
  - Proven in lab (FIX-2, 2026-11-30): inject (OCSPISAPIAppPool stopped on `root-ca01`; the address answers 503) · detected after the F2-02 fix (both accounts, Warning `SERVICE_FAILING`, topic OCSP_UNAVAILABLE) · fix · verify (pool and site Started) · rollback = the inject · proven three times (the pool can take more than a minute to stop; the script waits for a settled state).

```powershell
<#
Fix: the IIS application pool of the Online Responder (or its web site) is stopped on an OCSP host, so its address answers HTTP 503 or
nothing (fix script RP-19).
Run ON THE OCSP HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-OcspAppPool.ps1   (defaults: pool OCSPISAPIAppPool, site Default Web Site)

Why the fault happens: the responder's address (http://<host>/ocsp) is served by IIS from the application pool OCSPISAPIAppPool. When
that pool is stopped (by hand, or by rapid-fail protection after repeated crashes) or the web site is stopped, the address answers
HTTP 503 or does not answer at all, so no client gets an OCSP answer although the Online Responder service itself runs.
Why the fix works: starting the pool (and the site) makes IIS route /ocsp requests to the responder again.
Safety: the script only starts what is stopped; it changes no setting. A pool or site that is still starting or stopping is given 60
seconds to settle; if it does not, nothing is changed (this pool can take more than a minute to stop: then run the script again).
After a start the script waits up to 60 seconds for both to be Started.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in
the backup folder the script printed).
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-19-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the IIS configuration (applicationHost.config) and the state before the change; nothing is written to IIS's own backup store.
Undo: Stop-WebAppPool OCSPISAPIAppPool (only if the responder must be off on purpose).
#>
[CmdletBinding()]
param(
    # The IIS application pool of the Online Responder (OCSPISAPIAppPool is the name setup gives it).
    [string]$PoolName = 'OCSPISAPIAppPool',
    # The IIS web site that hosts /ocsp.
    [string]$SiteName = 'Default Web Site',
    # Folder for the copy of the IIS configuration and the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-19-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for the local test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line and ends the script with its exit code; an unexpected error is reported the same way.
$changed = $false
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
Import-Module WebAdministration
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
function Get-IisState([string]$Kind) {
    try { if ($Kind -eq 'pool') { return [string](Get-WebAppPoolState -Name $PoolName).Value }; return [string](Get-WebsiteState -Name $SiteName).Value }
    catch { return 'Unknown' }
}
# Reads the state every 2 seconds, for up to 60 seconds, until it is one of the wanted ones; returns the last state read.
function Wait-IisState([string]$Kind, [string[]]$Wanted) {
    $now = Get-IisState $Kind
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-IisState $Kind }
    return $now
}
function Format-Answer([int]$Code) { if ($Code -lt 0) { return 'no answer' }; return ('HTTP {0}' -f $Code) }
$ocsp = 'http://localhost/ocsp/'
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\AppPools\{0}' -f $PoolName))) { Exit-Result 1 ('Result: not fixed - no application pool {0}: run the script on the OCSP host, or give -PoolName. Nothing was changed.' -f $PoolName) }
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { Exit-Result 1 ('Result: not fixed - no web site {0} on this server: give -SiteName. Nothing was changed.' -f $SiteName) }
$settled = @('Started', 'Stopped')
$pool = Wait-IisState 'pool' $settled
if ($settled -notcontains $pool) { Exit-Result 1 ('Result: not fixed - the application pool {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $PoolName, $pool) }
$site = Wait-IisState 'site' $settled
if ($settled -notcontains $site) { Exit-Result 1 ('Result: not fixed - the web site {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $SiteName, $site) }
Write-Output ('Before: pool {0} {1}; site {2} {3}; GET /ocsp/ -> {4}' -f $PoolName, $pool, $SiteName, $site, (Format-Answer (Get-UrlStatus $ocsp)))
if ($pool -eq 'Started' -and $site -eq 'Started') { Exit-Result 0 'Result: nothing to do - pool and site already run.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -LiteralPath (Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config') -Destination $BackupPath
('Pool={0}; Site={1}' -f $pool, $site) | Out-File (Join-Path $BackupPath 'state-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'state-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change. A start that IIS refuses is not shown as an error: the states read below say what happened.
if ($site -ne 'Started') { $changed = $true; try { Start-Website -Name $SiteName } catch { Write-Output 'IIS did not accept the start of the web site.' } }
if ($pool -ne 'Started') { $changed = $true; try { Start-WebAppPool -Name $PoolName } catch { Write-Output 'IIS did not accept the start of the application pool.' } }
# 4. Verify: both started, and /ocsp/ handed to the responder (a bare GET of /ocsp/ is not an OCSP request: any answer but 503 or no
# answer means IIS hands it to the responder).
$site = Wait-IisState 'site' @('Started')
$pool = Wait-IisState 'pool' @('Started')
if ($site -ne 'Started' -or $pool -ne 'Started') { Exit-Result 2 ('Result: stopped partway - after waiting 60 seconds the web site is {0} and the application pool is {1}: see the System log (source WAS). The state before the change is in {2}.' -f $site, $pool, $BackupPath) }
Start-Sleep -Seconds 3
$code = Get-UrlStatus $ocsp
Write-Output ('After: pool {0}; site {1}; GET /ocsp/ -> {2}' -f (Get-IisState 'pool'), (Get-IisState 'site'), (Format-Answer $code))
if ($code -eq 503 -or $code -lt 0) { Exit-Result 2 ('Result: stopped partway - pool and site run, but /ocsp/ still gives {0}: if the pool stopped again, see the System log (source WAS). The state before the change is in {1}.' -f (Format-Answer $code), $BackupPath) }
Exit-Result 0 'Result: fixed - IIS hands OCSP requests to the responder again.'
```

## BUILD-2 (2026-11-30): the HTTP publication point of the second hierarchy

Owner-approved unattended session BUILD-2, Part C: faults injected one at a time on `sub-ca02` (`Example-Sub-CA2`), its publication share and
the `/pki` folder on `web01`, with the NIGHT-1 procedure (`docs/SCENARIOS.md` section 3.3). Already proven fixes were proven again on the new
CA: **RP-03** (the `pki` alias removed from DNS), **RP-01** (Certificate Services stopped on `sub-ca02`), **RP-11** (the CA's AIA object
deleted: AD will not keep the object without a certificate) and **RP-10** (its NTAuth value removed). RP-11 note: `certutil -dspublish` recreates
the AIA object with Full Control for **Cert Publishers**, while setup had given it to the CA's own computer account; both let the CA renew
(the CA computer is in Cert Publishers), and the lab restored the exported permissions to match the original exactly.

### RP-20: Publish a CRL again when its file is missing from the web publication folder (HTTP 404) (`Fix-WebCrlMissing.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`crl-file-missing-on-web`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `crl-file-missing-on-web`; class Repair
- Applies to:        `HTTP_404`, category `CDP`, topic `HTTP_NOT_FOUND`.
- Where to run:      On the CA host whose CRL the address names, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     CA administrator ("Manage CA") and local administrator on the CA host.
- Why it happens:    The file was deleted or never copied, or the CA writes its CRLs to a different folder than the one the web server serves. A CA only rewrites a publication file when it publishes a CRL (weekly for a base CRL), so a deleted file stays missing. Clients that cannot use LDAP (not domain-joined, devices, other forests) then fail revocation checking.
- Why the fix works: When the CA's publication list contains a file or share location that the web server serves (flag 1, and 64 for delta CRLs), publishing a CRL now makes the CA write fresh base and delta files there. Nothing else changes: a new CRL with the next number is what the CA would publish anyway at its next period.
- Safety:            The script acts only when the address answers 404, its file name belongs to this CA, the CA runs and answers (it waits up to 60 seconds for a CA that is starting), and the CA publishes to a share or folder besides its own CertEnroll folder; otherwise it stops without a change and says why. An address that answers 200 needs nothing; any other answer (none, 403, 500) is not a missing file and is refused. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-CrlUrl` (required): The HTTP CRL address that answers 404, from the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-20-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for a copy of the CA's current CRL files before the new publication (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups). · `-TimeoutSeconds` (optional; default `15`): Time limit in seconds for each test request.
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the address answers HTTP 200 after the CA published. Then run the health check: the Fail "The CRL could not be downloaded: HTTP 404" is gone.
- How to undo:       A published CRL is not taken back and needs no undo (the CA's previous CRL files are in the backup folder). To put the missing-file state back for a test, move the file out of the web folder again.
- Risk:              Low: the CA publishes a new CRL with the next number, which it would do anyway at its next period; nothing else changes.
- Restart impact:    None: no service restarts; the publication took about 4 seconds in the lab.
- Proven in lab (FIX-4B): inject 2026-12-14 · detect 2026-12-14 (Fail `HTTP_404` with the confirmed cause, both accounts) · fix 2026-12-14 · verify 2026-12-14 · undo 2026-12-14 (the base CRL file of the modern sub CA moved out of the web folder: Fail HTTP_404 with the confirmed cause, both accounts; refused with exit code 1 and nothing changed on a computer without Certificate Services and for another CA's file name; the reworded refusal (a CA that publishes to no share or folder) seen on the legacy root CA, with the script cut off before its backup step; fixed (exit 0, the one CRL publication the owner authorised for this cycle); a second run said nothing to do (exit 0); the HowToUndo (the file moved out of the web folder again, the address 404), then the same file moved back (hash-equal, 200); fixing again would publish a second CRL and was not run; final runs of both accounts equal to the baseline; backup folder for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (NIGHT-4): inject 2026-12-10 · detect 2026-12-10 (Fail HTTP_404 with the confirmed cause, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (the base CRL file of `Example-Sub-CA2` moved out of the web folder on `web01`; refused with exit code 1 and nothing changed on a computer without Certificate Services, for another CA's file name and for an address that does not answer; an address that answers 200 said nothing to do (exit 0); fixed on `sub-ca02` (exit 0, the one CRL publication the owner authorised for this cycle, D78); a second run said nothing to do (exit 0); the HowToUndo (the file moved out of the web folder again, the address 404), then the same file moved back (hash-equal, 200); fixing again would publish a second CRL and was not run; final runs of both accounts equal to the baseline; backup folder for Administrators and SYSTEM only)
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the HowToUndo (the CRL file moved out of the web folder again), then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (the file moved out of the web folder again (the missing-file state is back), then the script again; a published CRL itself is never taken back)
  - Proven in lab (BUILD-2): inject 2026-11-30 (base CRL file moved out of the web folder on `web01`) · detect (both accounts: Fail `HTTP_404`, first cause "never copied, or the CA writes to another folder": leads to the fix) · fix (404 -> 200, the CA rewrote base and delta) · verify (run equal to the baseline) · rollback: nothing to undo (a published CRL is a normal event) · `sub-ca02`, `web01`

```powershell
<#
Fix: a CRL (or delta CRL) that a CA names in its certificates is missing from the web folder: the HTTP address answers 404 (fix script RP-20).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a CA administrator ("Manage CA").
Example: .\Fix-WebCrlMissing.ps1 -CrlUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: the file was deleted or never copied, or the CA writes its CRLs to a different folder than the one the web
server serves. A CA only rewrites a publication file when it publishes a CRL (weekly for a base CRL), so a deleted file stays missing.
Clients that cannot use LDAP (not domain-joined, devices, other forests) then fail revocation checking.
Why the fix works: when the CA's publication list contains a file or share location that the web server serves (flag 1, and 64 for
delta CRLs), publishing a CRL now makes the CA write fresh base and delta files there. Nothing else changes: a new CRL with the next
number is what the CA would publish anyway at its next period.
Safety: the script acts only when the address answers 404, its file name belongs to this CA, the CA runs and answers, and the CA
publishes to a share or folder besides its own CertEnroll folder; otherwise it stops without a change and says why. An address that
answers 200 needs nothing; any other answer (none, 403, 500) is not a missing file and is refused.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-20-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the CA's current CRL files.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the CA was asked to publish but the
address does not serve the file yet; the CA's previous CRL files are in the backup folder the script printed).
Undo: a published CRL cannot be taken back, and nothing needs to be: the CA's previous CRL files are kept in the backup folder. To put
back the missing-file state for a test, move the file out of the web folder again.
#>
[CmdletBinding()]
param(
    # The HTTP CRL address that answers 404, from the finding.
    [Parameter(Mandatory = $true)][string]$CrlUrl,
    # Folder for a copy of the CA's current CRL files before the new publication (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-20-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# Certificate Services: its state is read every 2 seconds for up to 60 seconds, and before the publication the CA itself is asked every
# 2 seconds for up to 60 seconds (a CA that is still starting cannot publish).
function Get-SvcState { try { return [string](Get-Service -Name CertSvc).Status } catch { return 'Unknown' } }
function Wait-SvcState([string[]]$Wanted) {
    $now = Get-SvcState
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-SvcState }
    return $now
}
function Wait-CaAnswer {
    $caName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
    for ($i = 0; $i -lt 30; $i++) {
        if ($i -gt 0) { Start-Sleep -Seconds 2 }
        certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $caName) -ping 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    return $false
}
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $code = [int]$resp.StatusCode; $resp.Close(); return $code }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
# 1. Precheck (read-only).
if ($null -eq (Get-Service -Name CertSvc -ErrorAction SilentlyContinue)) { Exit-Result 1 'Result: not fixed - this computer has no Certificate Services: run the script on the CA host whose CRL is missing. Nothing was changed.' }
$before = Get-UrlStatus $CrlUrl
if ($before -eq 200) { Exit-Result 0 ('Result: nothing to do - {0} answers 200.' -f $CrlUrl) }
if ($before -ne 404) { Exit-Result 1 ('Result: not fixed - {0} answers {1}, not 404: this script repairs only a file missing from the web folder (no answer, 403 or 500 have other causes; see the finding). Nothing was changed.' -f $CrlUrl, $(if ($before -lt 0) { 'nothing' } else { $before })) }
$active = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$cfgKey = "HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\$active"
$fileName = [Uri]::UnescapeDataString(([Uri]$CrlUrl).Segments[-1])
$sanitized = (Get-ItemProperty $cfgKey).CommonName
if (-not $sanitized) { $sanitized = $active }
if (-not $fileName.StartsWith($sanitized, [StringComparison]::OrdinalIgnoreCase)) { Exit-Result 1 ('Result: not fixed - {0} is not a CRL file of this CA ({1}): run the script on the CA that the file name belongs to. Nothing was changed.' -f $fileName, $sanitized) }
$list = @((Get-ItemProperty $cfgKey).CRLPublicationURLs)
$targets = @($list | Where-Object { $_ -match '^(\d+):(\\\\|file:|[A-Za-z]:\\)' -and ([int]$Matches[1] -band 1) -and $_ -notmatch 'CertSrv\\CertEnroll' })
if ($targets.Count -eq 0) { Exit-Result 1 'Result: not fixed - the CA publishes CRLs to no share or folder besides CertEnroll: publishing will not reach the web folder. Copy the file by hand, and add the web folder as a CRL location (properties of the CA, Extensions tab). Nothing was changed.' }
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): start the CA first (RP-01), then run the script again. Nothing was changed.' -f $svcState) }
if (-not (Wait-CaAnswer)) { Exit-Result 1 'Result: not fixed - Certificate Services runs but the CA did not answer within 60 seconds, so it cannot publish: see the Application log (source CertificationAuthority). Nothing was changed.' }
Write-Output ('Before: {0} -> {1}; the CA publishes to: {2}' -f $CrlUrl, $before, ($targets -join ' ; '))
# 2. Backup: the CA's current CRL files (the new publication replaces them in every location).
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -Path (Join-Path $env:windir 'System32\CertSrv\CertEnroll\*.crl') -Destination $BackupPath
if (@(Get-ChildItem $BackupPath -Filter *.crl).Count -eq 0) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup of the current CRL files written to {0}' -f $BackupPath)
# 3. Change: publish a new base and delta CRL; the CA writes them to every location in its list.
$changed = $true
& certutil.exe -crl | Out-Null
if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - certutil -crl failed with exit code {0} (see the Application log, events 65/66); the CA may or may not have published. The CA''s previous CRL files are in {1}.' -f $LASTEXITCODE, $BackupPath) }
Start-Sleep -Seconds 3
# 4. Verify: the address answers 200 again.
$after = Get-UrlStatus $CrlUrl
Write-Output ('After: {0} -> {1}' -f $CrlUrl, $after)
if ($after -ne 200) { Exit-Result 2 ('Result: stopped partway - the CA published a new CRL, but {0} still answers {1}: the CA writes to a folder the web server does not serve, or it cannot write there (Application log events 65/66). The CA''s previous CRL files are in {2}.' -f $CrlUrl, $after, $BackupPath) }
Exit-Result 0 'Result: fixed - the CA published a new CRL and the address serves it again.'
```

### RP-21: Serve CRLs and CA certificates with the RFC content types (`Fix-WebCrlMimeType.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`http-content-type-wrong`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `http-content-type-wrong`; class Repair
- Applies to:        `CONTENT_WRONG_TYPE`, topic `HTTP_CONTENT_LABEL`.
- Where to run:      On the IIS web server that serves the publication folder, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the web server.
- Why it happens:    Someone changed the MIME map of the site or folder (or of the whole server), or the folder was created on a server whose MIME map was customised. RFC 5280 says a server that publishes a CRL over HTTP SHOULD label it application/pkix-crl, and RFC 2585 defines application/pkix-crl and application/pkix-cert. Windows clients ignore the label, but other clients and devices (appliances, Java and OpenSSL-based software) may refuse a CRL labelled text/plain or text/html, so revocation checking fails for them.
- Why the fix works: A mimeMap at the publication folder's own location overrides any inherited mapping; IIS then sends the RFC types.
- Safety:            The script changes nothing when the CRL is already served as application/pkix-crl; it changes only the .crl and .crt entries of that one folder, after it has copied the IIS configuration and the folder's content types into its backup folder (owner decision D32). Before any change it checks that the site exists and that the test address lies inside the folder (a mistyped folder would otherwise get a map no address uses). Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-SitePath` (required): IIS path of the publication folder, for example "Default Web Site/pki". · `-TestUrl` (required): One .crl address in that folder, from the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-21-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the copy of the IIS configuration and of the folder's content types taken before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups). · `-TimeoutSeconds` (optional; default `15`): Time limit in seconds for each test request.
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the CRL address is now served as application/pkix-crl. Then run the health check: the Warnings "served with Content-Type text/plain" are gone.
- How to undo:       Run the lines the script printed after "Undo:": they put back the content types the folder served before. The IIS configuration as it was before the change is copied in the backup folder (applicationHost.config), for reference.
- Risk:              Low: it changes the .crl and .crt content types of that one folder, after a copy of the IIS configuration.
- Restart impact:    None: IIS applies the folder setting by itself (about 2 seconds in the lab).
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Warning CONTENT_WRONG_TYPE, Confirmed, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (on the web server (this computer): refused with exit code 1, no backup and nothing changed for a folder that does not hold the test address and for an unknown site (the first refusal check of this session found the old check let a mistyped folder through: it ended with exit code 2 and a stray location block, now removed; the script was given the folder check and the cycle repeated); fixed (exit 0); the printed undo lines run, the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); the IIS configuration file hash-equal to the copy taken before the cycle; no IIS-store backups; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-12): inject 2026-12-08 · detect 2026-12-08 (Warning `CONTENT_WRONG_TYPE`, cause `http-content-type-wrong` confirmed (administrator and normal user)) · fix 2026-12-08 · verify 2026-12-08 · undo 2026-12-08 (the printed undo lines run (text/plain again), then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only, with a copy of applicationHost.config and no backup in IIS's own store)
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 (Warning `CONTENT_WRONG_TYPE`, topic `HTTP_CONTENT_LABEL` (administrator and normal user)) · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (appcmd restore backup of the backup the script made: text/plain again; the script again)
  - Proven in lab (BUILD-2): inject 2026-11-30 (`.crl` mapped to `text/plain` at `/pki`) · **not detected** by the product (B2-08: the Content-Type is read into evidence and never judged) · fix (`text/plain` -> `application/pkix-crl`) · verify · rollback proven (the script's IIS backup restored: `text/plain` again), fixed again · `web01`

```powershell
<#
Fix: a PKI publication folder on IIS serves CRL files (.crl) or CA certificates (.crt) with a wrong Content-Type (fix script RP-21).
Run ON THE WEB SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. Uses only appcmd.exe (part of IIS).
Example: .\Fix-WebCrlMimeType.ps1 -SitePath "Default Web Site/pki" -TestUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: someone changed the MIME map of the site or folder (or of the whole server), or the folder was created on a server
whose MIME map was customised. RFC 5280 says a server that publishes a CRL over HTTP SHOULD label it application/pkix-crl,
and RFC 2585 defines application/pkix-crl and application/pkix-cert. Windows clients ignore the label, but other clients and devices
(appliances, Java and OpenSSL-based software) may refuse a CRL labelled text/plain or text/html, so revocation checking fails for them.
Why the fix works: a mimeMap at the publication folder's own location overrides any inherited mapping; IIS then sends the RFC types.
Safety: the script changes nothing when the CRL is already served as application/pkix-crl; it changes only the .crl and .crt entries of
that one folder, after it has copied the IIS configuration and the folder's content types into its backup folder.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-21-<time> (or -BackupPath), with access for Administrators and SYSTEM only.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (run the printed undo lines; the IIS
configuration as it was is in the printed backup folder).
Undo: the script prints the exact commands at the end ("Undo: ..."): they put back the content types the folder served before.
#>
[CmdletBinding()]
param(
    # IIS path of the publication folder, for example "Default Web Site/pki".
    [Parameter(Mandatory = $true)][string]$SitePath,
    # One .crl address in that folder, from the finding.
    [Parameter(Mandatory = $true)][string]$TestUrl,
    # Folder for the copy of the IIS configuration taken before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-21-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $appcmd)) { Exit-Result 1 'Result: not fixed - appcmd.exe not found: run this on the IIS server that serves the publication folder. Nothing was changed.' }
function Get-ContentType([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000
    $resp = $r.GetResponse(); try { return [string]$resp.ContentType } finally { $resp.Close() }
}
$wanted = [ordered]@{ '.crl' = 'application/pkix-crl'; '.crt' = 'application/pkix-cert' }
# 1. Precheck (read-only).
$before = Get-ContentType $TestUrl
Write-Output ('Before: {0} -> Content-Type {1}' -f $TestUrl, $before)
if ($before -eq $wanted['.crl']) { Exit-Result 0 ('Result: nothing to do - {0} is already served as {1}.' -f $TestUrl, $before) }
# The folder must be one this server serves, and the test address must lie inside it: appcmd accepts any path under a site, so a
# mistyped folder would otherwise get a map that no address uses.
$site = ($SitePath -split '/', 2)[0]
$sub = ''; if ($SitePath -match '/') { $sub = '/' + (($SitePath -split '/', 2)[1]).Trim('/') }
$siteOut = & $appcmd list site $site
if ($LASTEXITCODE -ne 0 -or -not $siteOut) { Exit-Result 1 ('Result: not fixed - there is no IIS site "{0}" on this server. Nothing was changed.' -f $site) }
if ($sub -and $sub -ne '/' -and -not ([Uri]$TestUrl).AbsolutePath.StartsWith($sub + '/', [StringComparison]::OrdinalIgnoreCase)) { Exit-Result 1 ('Result: not fixed - the test address {0} is not in the folder {1}, so the change could not be checked. Nothing was changed.' -f $TestUrl, $SitePath) }
$current = & $appcmd list config $SitePath -section:system.webServer/staticContent
if ($LASTEXITCODE -ne 0) { Exit-Result 1 ('Result: not fixed - {0} is not an IIS path on this server. Nothing was changed.' -f $SitePath) }
# 2. Backup: a copy of the IIS configuration and of the folder's content types, in the backup folder.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -LiteralPath (Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config') -Destination $BackupPath
($current -join "`r`n") | Out-File (Join-Path $BackupPath 'staticContent-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'staticContent-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# The undo, worked out before the change: per extension, the folder's entry goes, and the content type it served before comes back.
$undo = New-Object System.Collections.ArrayList
foreach ($ext in $wanted.Keys) {
    [void]$undo.Add(('Undo: & "{0}" set config "{1}" -section:system.webServer/staticContent "/-[fileExtension=''{2}'']" /commit:apphost' -f $appcmd, $SitePath, $ext))
    $old = [regex]::Match(($current -join "`n"), ('fileExtension="{0}" mimeType="([^"]+)"' -f [regex]::Escape($ext)))
    if ($old.Success) { [void]$undo.Add(('Undo: & "{0}" set config "{1}" -section:system.webServer/staticContent "/+[fileExtension=''{2}'',mimeType=''{3}'']" /commit:apphost' -f $appcmd, $SitePath, $ext, $old.Groups[1].Value)) }
}
# 3. Change: at the folder's location, replace the map of each extension with the RFC type.
$changed = $true
foreach ($ext in $wanted.Keys) {
    if (($current -join "`n") -match [regex]::Escape("fileExtension=""$ext""")) {
        & $appcmd set config $SitePath -section:system.webServer/staticContent "/-[fileExtension='$ext']" /commit:apphost | Out-Null
    }
    & $appcmd set config $SitePath -section:system.webServer/staticContent "/+[fileExtension='$ext',mimeType='$($wanted[$ext])']" /commit:apphost | Out-Null
    if ($LASTEXITCODE -ne 0) { Exit-Result 2 ("Result: stopped partway - setting the map for $ext failed; the undo lines below put the old types back, and the IIS configuration as it was is in {0}." -f $BackupPath) }
}
Start-Sleep -Seconds 2
# 4. Verify.
$after = Get-ContentType $TestUrl
Write-Output ('After: {0} -> Content-Type {1}' -f $TestUrl, $after)
if ($after -ne $wanted['.crl']) { Exit-Result 2 ("Result: stopped partway - the map is set but the address is still served as $after (a web.config in the folder may override it); the undo lines below put the old types back, and the IIS configuration as it was is in {0}." -f $BackupPath) }
Exit-Result 0 'Result: fixed - CRLs and CA certificates in that folder are served with the RFC content types.'
```

### RP-22: Allow the delta CRL's plus sign on the publication folder (IIS double escaping) (`Fix-WebDoubleEscaping.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`web-double-escaping-off`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `web-double-escaping-off`; class Repair
- Applies to:        `HTTP_404`, message like "*delta CRL could not be downloaded*".
- Where to run:      On the IIS web server that serves the publication folder, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the web server.
- Why it happens:    AD CS names delta CRLs <CA name>+.crl. IIS request filtering treats "+" as a risky character (it may be decoded as a space) and, unless double escaping is allowed, rejects the request with 404.11. Clients that use HTTP then never get the delta CRL, and revocations published since the last base CRL stay unknown to them (with a weekly base: up to a week).
- Why the fix works: AllowDoubleEscaping=true on the publication folder only lets IIS serve the file name as it is. The folder holds only static, signed CRL and certificate files, so the usual reason for the filter (scripts that misparse paths) does not apply.
- Safety:            The script acts only on a URL with a plus sign that answers 404 (404.11 when IIS names the substatus), whose file is in the folder on disk, while double escaping is off for that folder. It refuses an address outside the folder, a missing file (RP-20), any other answer and a second run. It changes that one setting of that one folder, after it has copied the IIS configuration and the folder's request filtering into its backup folder (owner decision D32). Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-SitePath` (required): IIS path of the publication folder, for example "Default Web Site/pki". · `-DeltaUrl` (required): The delta CRL address (with "+") that answers 404, from the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-22-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the copy of the IIS configuration and of the folder's request filtering taken before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups). · `-TimeoutSeconds` (optional; default `15`): Time limit in seconds for each test request.
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the delta CRL address answers HTTP 200. Then run the health check: the Fail "The delta CRL could not be downloaded: HTTP 404" is gone.
- How to undo:       Run the line the script printed after "Undo:": it turns double escaping off again for that folder only. The IIS configuration as it was before the change is copied in the backup folder (applicationHost.config), for reference.
- Risk:              Low: it allows double escaping on the publication folder only, which holds only static signed files; a URL without a plus sign is refused.
- Restart impact:    None: IIS applies the folder setting by itself (about 2 seconds in the lab).
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Fail with the confirmed cause, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (the printed undo line run (exit 0, double escaping off again, the delta answered 404), the fault back; refused with exit code 1 and nothing changed for an address without a plus sign and for an address outside the folder; fixed (exit 0); fixed again (exit 0); a second run said nothing to do (exit 0); the folder settings equal to before, no backup in the IIS store; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-12): inject 2026-12-08 · detect 2026-12-08 (Fail `HTTP_404` "The delta CRL could not be downloaded", cause `web-double-escaping-off` confirmed from the IIS substatus 404.11 (administrator and normal user)) · fix 2026-12-08 · verify 2026-12-08 · undo 2026-12-08 (the printed undo line run (double escaping off again, the delta answered 404), then the script again; a second run said nothing to do; refused: a URL without a plus sign; backup folder under %ProgramData% for Administrators and SYSTEM only, with a copy of applicationHost.config and no backup in IIS's own store)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 (Fail `HTTP_404` "The delta CRL could not be downloaded", cause `web-double-escaping-off` confirmed when the web server names the IIS substatus 404.11 (its detailed error page; IIS shows it to remote clients only when detailed errors are on); otherwise the cause stays unconfirmed and nothing is offered) · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run (double escaping off again, the delta answered 404 and was detected), then the script again; refused: an address outside the folder, a missing file, a URL without a plus sign, an unknown IIS path, a second run)
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 (Fail `HTTP_404` "The delta CRL could not be downloaded", cause `web-double-escaping-off` confirmed when the web server names the IIS substatus 404.11 (its detailed error page; IIS shows it to remote clients only when detailed errors are on); otherwise the cause stays unconfirmed and nothing is offered) · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (appcmd restore backup of the backup the script made: the delta answers 404 again; the script again)
  - Proven in lab (BUILD-2): inject 2026-11-30 (`allowDoubleEscaping=false` at `/pki`: the delta answers 404, the base 200) · detect (both accounts: Fail `HTTP_404` "the delta CRL could not be downloaded"; **first cause wrong**, B2-09: the double-escaping cause sits only under HTTP 400) · fix (404 -> 200) · verify · rollback proven (IIS backup restored: 404 again), fixed again · `web01`

```powershell
<#
Fix: the delta CRL (a file name with a plus sign, such as Example-Sub-CA2+.crl) cannot be downloaded from IIS: HTTP 404
(IIS substatus 404.11, "double escape sequence"), while the base CRL in the same folder downloads (fix script RP-22).
Run ON THE WEB SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. Uses only appcmd.exe (part of IIS).
Example: .\Fix-WebDoubleEscaping.ps1 -SitePath "Default Web Site/pki" -DeltaUrl http://pki.corp.example.test/pki/Example-Sub-CA2+.crl

Why the fault happens: AD CS names delta CRLs <CA name>+.crl. IIS request filtering treats "+" as a risky character (it may be decoded
as a space) and, unless double escaping is allowed, rejects the request with 404.11. Clients that use HTTP then never get the delta
CRL, and revocations published since the last base CRL stay unknown to them (with a weekly base: up to a week).
Why the fix works: allowDoubleEscaping=true on the publication folder only lets IIS serve the file name as it is. The folder holds only
static, signed CRL and certificate files, so the usual reason for the filter (scripts that misparse paths) does not apply.
Safety: the script acts only on a URL with a plus sign that answers 404 (IIS 404.11 when IIS names it), whose file is in the
folder on disk, while double escaping is off for that folder; it changes that one setting of that one folder, after it has copied
the IIS configuration and the folder's request filtering into its backup folder. It refuses an address outside the folder, a missing
file (RP-20), any other answer and a second run.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-22-<time> (or -BackupPath), with access for Administrators and SYSTEM only.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the IIS configuration before the change, and the printed undo line turns double escaping off again).
Undo: the script prints the exact command at the end ("Undo: ..."): it turns double escaping off again for that folder.
#>
[CmdletBinding()]
param(
    # IIS path of the publication folder, for example "Default Web Site/pki".
    [Parameter(Mandatory = $true)][string]$SitePath,
    # The delta CRL address (with "+") that answers 404, from the finding.
    [Parameter(Mandatory = $true)][string]$DeltaUrl,
    # Folder for the copy of the IIS configuration taken before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-22-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $appcmd)) { Exit-Result 1 'Result: not fixed - appcmd.exe not found: run this on the IIS server that serves the publication folder. Nothing was changed.' }
# The status of one anonymous GET, and the IIS substatus its error page names (IIS names it to a request from the server itself).
function Get-UrlAnswer([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.AllowAutoRedirect = $false; $r.Timeout = $TimeoutSeconds * 1000
    $resp = $null
    try { $resp = $r.GetResponse() }
    catch [Net.WebException] { if ($null -eq $_.Exception.Response) { return [pscustomobject]@{ Code = -1; Sub = '' } }; $resp = $_.Exception.Response }
    try {
        $sub = ''
        if ([int]$resp.StatusCode -eq 404) {
            $sr = New-Object IO.StreamReader($resp.GetResponseStream())
            $m = [regex]::Match($sr.ReadToEnd(), 'Detailed Error - (404\.[0-9]{1,2}) - ')
            if ($m.Success) { $sub = $m.Groups[1].Value }
        }
        return [pscustomobject]@{ Code = [int]$resp.StatusCode; Sub = $sub }
    }
    finally { $resp.Close() }
}
# 1. Precheck (read-only).
if ($DeltaUrl -notmatch '\+|%2B') { Exit-Result 1 'Result: not fixed - the URL has no plus sign: this fix does not apply (a missing file is RP-20). Nothing was changed.' }
$u = [Uri]$DeltaUrl
# The folder: the IIS virtual directory that SitePath names (or the one it lies in), and its folder on disk.
$site, $vpath = $SitePath.Trim('/') -split '/', 2
$vpath = '/' + [string]$vpath
$xml = [xml]((& $appcmd list vdir /xml) -join "`n")
$best = $null
foreach ($v in @($xml.appcmd.VDIR)) {
    $name = ([string]$v.'VDIR.NAME').TrimEnd('/')
    $want = ('{0}{1}' -f $site, $vpath).TrimEnd('/')
    if (($want -eq $name -or $want.StartsWith($name + '/', [StringComparison]::OrdinalIgnoreCase)) -and ($null -eq $best -or $name.Length -gt $best.Name.Length)) { $best = [pscustomobject]@{ Name = $name; Path = [string]$v.physicalPath } }
}
if ($null -eq $best) { Exit-Result 1 ('Result: not fixed - {0} is not an IIS folder on this server. Nothing was changed.' -f $SitePath) }
$rest = ('{0}{1}' -f $site, $vpath).TrimEnd('/').Substring($best.Name.Length).TrimStart('/')
$folder = [Environment]::ExpandEnvironmentVariables($best.Path)
if ($rest) { $folder = Join-Path $folder ($rest -replace '/', '\') }
$urlFolder = $u.AbsolutePath.Substring(0, $u.AbsolutePath.LastIndexOf('/'))
if ([Uri]::UnescapeDataString($urlFolder).TrimEnd('/') -ne $vpath.TrimEnd('/') -and -not ($vpath -eq '/' -and $urlFolder -eq '')) { Exit-Result 1 ('Result: not fixed - the address {0} is not in the folder {1}: give the IIS path of the folder that serves it. Nothing was changed.' -f $DeltaUrl, $SitePath) }
$file = Join-Path $folder ([Uri]::UnescapeDataString($u.AbsolutePath.Substring($u.AbsolutePath.LastIndexOf('/') + 1)))
if (-not (Test-Path -LiteralPath $file)) { Exit-Result 1 ('Result: not fixed - {0} is not in the folder on disk: the file is missing (RP-20 copies it), IIS did not refuse it. Nothing was changed.' -f $file) }
$before = Get-UrlAnswer $DeltaUrl
if ($before.Code -eq 200) { Exit-Result 0 ('Result: nothing to do - {0} answers 200.' -f $DeltaUrl) }
if ($before.Code -ne 404) { Exit-Result 1 ('Result: not fixed - {0} answers {1}, not 404: this fix does not apply. Nothing was changed.' -f $DeltaUrl, $before.Code) }
if ($before.Sub -and $before.Sub -ne '404.11') { Exit-Result 1 ('Result: not fixed - IIS answers {0}, not 404.11 (a refused double escape sequence): this fix does not apply. Nothing was changed.' -f $before.Sub) }
$cfg = (& $appcmd list config $SitePath -section:system.webServer/security/requestFiltering) -join "`n"
if ($LASTEXITCODE -ne 0) { Exit-Result 1 ('Result: not fixed - the request filtering of {0} could not be read. Nothing was changed.' -f $SitePath) }
if ($cfg -match 'allowDoubleEscaping="true"') { Exit-Result 1 'Result: not fixed - double escaping is already allowed for this folder: the 404 has another cause. Nothing was changed.' }
Write-Output ('Before: {0} -> 404{1}; the file is in {2}; allowDoubleEscaping is off' -f $DeltaUrl, $(if ($before.Sub) { ' (IIS ' + $before.Sub + ')' } else { '' }), $folder)
# 2. Backup: a copy of the IIS configuration and of the folder's request filtering, in the backup folder.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -LiteralPath (Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config') -Destination $BackupPath
$cfg | Out-File (Join-Path $BackupPath 'requestFiltering-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'requestFiltering-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = 'Undo: & "{0}" set config "{1}" -section:system.webServer/security/requestFiltering /allowDoubleEscaping:false /commit:apphost' -f $appcmd, $SitePath
# 3. Change: allow double escaping for the publication folder only.
$changed = $true
& $appcmd set config $SitePath -section:system.webServer/security/requestFiltering /allowDoubleEscaping:true /commit:apphost | Out-Null
if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - appcmd could not make the change; the IIS configuration as it was is in {0}.' -f $BackupPath) }
Start-Sleep -Seconds 2
# 4. Verify.
$after = Get-UrlAnswer $DeltaUrl
Write-Output ('After: {0} -> {1}' -f $DeltaUrl, $after.Code)
if ($after.Code -ne 200) { Exit-Result 2 ('Result: stopped partway - double escaping is now allowed, but the address still answers {0}: run the undo line below if this change is unwanted. The IIS configuration as it was is in {1}.' -f $after.Code, $BackupPath) }
Exit-Result 0 'Result: fixed - the delta CRL downloads again.'
```

### RP-23: Give the CA back its write right on the publication share (web copy stale) (`Fix-CrlShareWrite.ps1`)
- Offered by the product: no, under revision: Repaired in FIX-6 for AUDIT-6B A6B-14 (the CA's computer account is read from AD, other hosts and deny entries are refused, the printed undo puts back exactly what the run changed) and re-proven in the lab in FIX-6. Not offerable while its cause cannot be confirmed (docs/ROADMAP.md, engine gaps: reading the share rights or the CA's publication events needs an owner decision). Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `crl-share-write-denied`; class Repair
- Applies to:        `STALE_DATA`, topic `CRL_STALE`, message like "http*".
- Where to run:      On the server that holds the publication share (the web server), in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on that server and read access to AD (any domain user); with -CaHost also CA administrator on the CA and PowerShell remoting to it.
- Why it happens:    The CA service runs as Local System and writes to a remote share as its computer account. When that account loses its share right (or its NTFS right on the folder), every publication to the share fails (CA events 65/66, "could not publish") while AD and the CA's local folder still get the new CRL. HTTP clients keep downloading the old CRL until it expires, so recent revocations are invisible to them, and when it expires their revocation checks fail.
- Why the fix works: The share right "Change" and NTFS "Modify" for the CA's computer account (and nobody else) let the CA write again; publishing a CRL then refreshes the web copy at once instead of at the next scheduled publication.
- Safety:            The script grants only the missing right(s), only to the CA's computer account, which it reads from AD (the CA's Enrollment Services object names its host), after saving the share rights and the folder ACL. It refuses a CA that AD does not list, a -CaHost that is not the CA's host and a Deny entry for the account (set on purpose), and it changes nothing when both rights are there. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-ShareName` (required): The share the CA publishes to, for example PKI$ (from the CA's CRL publication list). · `-CaName` (required): The CA's name as AD lists it under Enrollment Services, from the finding. The script reads the CA's computer account from AD. · `-CaHost` (optional; default `''`): Optional: the CA host's DNS name; it must be the host AD names for the CA. With it the script asks the CA to publish a CRL at once (CA administrator rights and PowerShell remoting to the CA host). Without it, run "certutil -crl" on the CA yourself. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-23-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the share rights and the folder ACL (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads the share and folder rights and, with -CaHost, checks that the CA rewrote its CRL files on the share. Then run the health check: the Warnings "serves base (or delta) CRL number ... but the CA holds number ..." on the HTTP addresses are gone.
- How to undo:       Run the line the script printed after "Undo:": it puts the CA account's share entry back as it was and restores the folder ACL from the backup (icacls restores it on the parent folder).
- Risk:              Low: it grants only the missing right, only to the CA's own computer account, after saving the share rights and the folder ACL.
- Restart impact:    None: no service restarts; the optional publication is a normal CRL publication.
- Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run (the share right gone again; the next publication was refused and detected), then the script again; refused: a CA not in AD, another CA host, a deny entry, a second run)
- Earlier sessions:
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 (Warning `STALE_DATA`, topic `CRL_STALE` (administrator and normal user)) · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (Revoke-SmbShareAccess for the CA account (the same action as the inject; the next publication was refused again), then the script again)
  - Proven in lab (BUILD-2): inject 2026-11-30 (share right of the CA computer account removed, then a CRL published: CA events 66, web serves CRL 04 while the CA and AD hold 05) · detect (both accounts: Warning `STALE_DATA` Confirmed, first cause "one publication location failed": right) · fix (right restored, CRL published, both files rewritten) · verify (run equal to the baseline) · rollback = the inject · `web01`, `sub-ca02`

```powershell
<#
Fix: the web copy of a CA's CRLs is stale (the web serves an older CRL number than the CA and AD) because the CA can no longer write
to the file share it publishes to (fix script RP-23).
Run ON THE WEB SERVER THAT HOLDS THE SHARE, in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-CrlShareWrite.ps1 -ShareName 'PKI$' -CaName 'Example-Sub-CA2' -CaHost sub-ca02.corp.example.test

Why the fault happens: the CA service runs as Local System and writes to a remote share as its computer account. When that account
loses its share right (or its NTFS right on the folder), every publication to the share fails (CA events 65/66, "could not publish")
while AD and the CA's local folder still get the new CRL. HTTP clients keep downloading the old CRL until it expires, so recent
revocations are invisible to them, and when it expires their revocation checks fail.
Why the fix works: the share right "Change" and NTFS "Modify" for the CA's computer account (and nobody else) let the CA write again;
publishing a CRL then refreshes the web copy at once instead of at the next scheduled publication.
Safety: the script grants only the missing right(s), only to the CA's computer account read from AD (the CA's Enrollment Services
object names its host), after saving the share rights and the folder ACL. It refuses a CA that AD does not list, a -CaHost that is not
the CA's host and a Deny entry for the account, and it changes nothing when both rights are there.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): the share entry as it was and the folder ACL from the backup.
#>
[CmdletBinding()]
param(
    # The share the CA publishes to, for example PKI$ (from the CA's CRL publication list).
    [Parameter(Mandatory = $true)][string]$ShareName,
    # The CA's name as AD lists it under Enrollment Services, for example Example-Sub-CA2. The script reads the CA's computer account from AD.
    [Parameter(Mandatory = $true)][string]$CaName,
    # Optional: the CA host's DNS name; when given, it must be the host AD names for the CA, and the script asks the CA to publish a CRL
    # at once (needs CA administrator rights and PowerShell remoting to the CA host). Without it, run "certutil -crl" on the CA yourself.
    [string]$CaHost = '',
    # Folder for the backup of the share rights and the folder ACL (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-23-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# 1. Precheck (read-only).
$share = Get-SmbShare -Name $ShareName -ErrorAction SilentlyContinue
if ($null -eq $share) { Exit-Result 1 ('Result: not fixed - no share {0} on this server: run the script on the server that holds it. Nothing was changed.' -f $ShareName) }
# The CA's computer account comes from AD: its Enrollment Services object names its host, the host names its computer account.
$cfg = [string]([adsi]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$es = New-Object DirectoryServices.DirectorySearcher([adsi]('LDAP://CN=Enrollment Services,CN=Public Key Services,CN=Services,{0}' -f $cfg), ('(cn={0})' -f ($CaName -replace '([\\*()])', '\$1')), @('dNSHostName'))
$caObj = $es.FindOne()
if ($null -eq $caObj -or -not $caObj.Properties['dnshostname']) { Exit-Result 1 ('Result: not fixed - {0} is not an Enterprise CA of this forest (no Enrollment Services object with a host): give the share rights to another CA by hand. Nothing was changed.' -f $CaName) }
$caDns = [string]$caObj.Properties['dnshostname'][0]
if ($CaHost -and $CaHost.TrimEnd('.') -ne $caDns) { Exit-Result 1 ('Result: not fixed - {0} is not the host of {1}: AD names {2}. Nothing was changed.' -f $CaHost, $CaName, $caDns) }
$forest = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name
$cs = New-Object DirectoryServices.DirectorySearcher([adsi]('GC://{0}' -f $forest), ('(&(objectCategory=computer)(dNSHostName={0}))' -f $caDns), @('objectSid'))
$comp = @($cs.FindAll())
if ($comp.Count -ne 1) { Exit-Result 1 ('Result: not fixed - {0} computer accounts carry the host name {1}: check by hand. Nothing was changed.' -f $comp.Count, $caDns) }
$sid = (New-Object Security.Principal.SecurityIdentifier([byte[]]$comp[0].Properties['objectsid'][0], 0)).Value
$account = (New-Object Security.Principal.SecurityIdentifier($sid)).Translate([Security.Principal.NTAccount]).Value
$isCa = { param($name) try { (New-Object Security.Principal.NTAccount($name)).Translate([Security.Principal.SecurityIdentifier]).Value -eq $sid } catch { $false } }
# A deny entry for the CA's account was set on purpose: the script does not override it.
if (@(Get-SmbShareAccess -Name $ShareName | Where-Object { $_.AccessControlType -eq 'Deny' -and (& $isCa $_.AccountName) }).Count -gt 0 -or
    @((Get-Acl $share.Path).Access | Where-Object { $_.AccessControlType -eq 'Deny' -and (& $isCa ([string]$_.IdentityReference)) }).Count -gt 0) {
    Exit-Result 1 ('Result: not fixed - a Deny entry for {0} is on the share or its folder: it was set on purpose; remove it by hand if the CA should publish here. Nothing was changed.' -f $account)
}
function Test-Rights {
    $sa = @(Get-SmbShareAccess -Name $ShareName | Where-Object { $_.AccessControlType -eq 'Allow' -and (& $isCa $_.AccountName) })
    $s = @($sa | Where-Object { $_.AccessRight -in 'Change', 'Full' }).Count -gt 0
    $n = @((Get-Acl $share.Path).Access | Where-Object { $_.AccessControlType -eq 'Allow' -and ($_.FileSystemRights -band [Security.AccessControl.FileSystemRights]::Modify) -eq [Security.AccessControl.FileSystemRights]::Modify -and (& $isCa ([string]$_.IdentityReference)) }).Count -gt 0
    return @{ Share = $s; Ntfs = $n; ShareRight = $(if ($sa.Count -gt 0) { [string]$sa[0].AccessRight } else { '' }) }
}
$r = Test-Rights
Write-Output ('Before: share {0} ({1}): {2} (the computer account of {3}, from AD): share Change = {4}; NTFS Modify = {5}' -f $ShareName, $share.Path, $account, $CaName, $r.Share, $r.Ntfs)
if ($r.Share -and $r.Ntfs) { Exit-Result 0 'Result: nothing to do - the CA account has both rights: the cause is elsewhere (firewall to TCP 445, the path in the CA list, a renamed share).' }
# 2. Backup: the share rights and the folder ACL.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($backupSid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($backupSid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Get-SmbShareAccess -Name $ShareName | Export-Clixml (Join-Path $BackupPath 'share-access.xml')
$aclFile = Join-Path $BackupPath 'folder-acl.txt'
& icacls.exe $share.Path /save $aclFile | Out-Null
if (-not (Test-Path $aclFile)) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# The undo puts back exactly what this run changes: the share entry as it was, and the folder ACL (icacls restores it on the parent).
$parts = @()
if (-not $r.Share) {
    $parts += ("Revoke-SmbShareAccess -Name '{0}' -AccountName '{1}' -Force" -f $ShareName, $account)
    if ($r.ShareRight) { $parts += ("Grant-SmbShareAccess -Name '{0}' -AccountName '{1}' -AccessRight {2} -Force" -f $ShareName, $account, $r.ShareRight) }
}
if (-not $r.Ntfs) { $parts += ('icacls.exe "{0}" /restore "{1}"' -f (Split-Path -Parent $share.Path), $aclFile) }
$undo = 'Undo: ' + ($parts -join '; ')
# 3. Change: only the missing right(s), only for the CA's computer account.
$changed = $true
if (-not $r.Share) { Grant-SmbShareAccess -Name $ShareName -AccountName $account -AccessRight Change -Force | Out-Null }
if (-not $r.Ntfs) { & icacls.exe $share.Path /grant ('*{0}:(OI)(CI)M' -f $sid) | Out-Null }
# 4. Verify: rights present; optionally publish and see the files refreshed.
$r2 = Test-Rights
Write-Output ('After: share Change = {0}; NTFS Modify = {1}' -f $r2.Share, $r2.Ntfs)
if (-not ($r2.Share -and $r2.Ntfs)) { Exit-Result 2 ('Result: stopped partway - a right is still missing: check the share and folder by hand. The state before the change is in {0}.' -f $BackupPath) }
if ($CaHost) {
    $t0 = Get-Date
    $exit = Invoke-Command -ComputerName $caDns -ScriptBlock { & certutil.exe -crl | Out-Null; $LASTEXITCODE }
    Write-Output ('certutil -crl on {0}: exit {1}' -f $caDns, $exit)
    Start-Sleep -Seconds 3
    $fresh = @(Get-ChildItem $share.Path -Filter *.crl | Where-Object { $_.LastWriteTime -ge $t0.AddSeconds(-5) })
    Write-Output ('CRL files rewritten by the CA: {0}' -f (($fresh | ForEach-Object Name) -join ', '))
    if ($fresh.Count -eq 0) { Exit-Result 2 ('Result: stopped partway - the rights are back but the CA did not write to the share: check its Application log (events 65/66) and the firewall (TCP 445). The state before the change is in {0}.' -f $BackupPath) }
    Exit-Result 0 'Result: fixed - the CA writes to the share again and the web copy is current.'
}
Exit-Result 0 'Result: fixed - the CA may write to the share again. Next: on the CA, run "certutil -crl" (or wait for its next publication) to refresh the web copy.'
```

### RP-24: Start the web site that serves the PKI publication folder (`Fix-PkiWebSite.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`web-site-stopped`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `web-site-stopped`; class Repair
- Applies to:        `TCP_FAIL`, message like "*does not accept connections on TCP 80*"; or `TIMEOUT`, message like "*does not accept connections on TCP 80*".
- Where to run:      On the IIS web server named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the web server.
- Why it happens:    The site (or its application pool, or the whole web service) was stopped by hand, during maintenance, or by a port conflict at start-up. Domain clients may still fall back to LDAP, but every other client fails revocation checking, and all clients first wait for the HTTP address to time out.
- Why the fix works: Starting the web service, the site and its pool lets IIS listen on port 80 again; the files never went away.
- Safety:            The script only starts what is stopped; it changes no setting and stops when the site does not exist. The web service, the site and its pool, when still starting or stopping, get 60 seconds each to settle; otherwise nothing is changed. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-SiteName` (optional; default `'Default Web Site'`): The IIS web site that serves the publication folder. · `-TestUrl` (required): One CRL address on that site, from the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-24-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups). · `-TimeoutSeconds` (optional; default `15`): Time limit in seconds for each test request.
- How to verify:     The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the CRL address answers HTTP 200. Then run the health check: the Fails "does not accept connections on TCP 80" are gone.
- How to undo:       Stop-Website -Name <site> (only for a test).
- Risk:              Low: it only starts what is stopped and changes no setting.
- Restart impact:    None: the site was not running; starting it took about 4 to 6 seconds in the lab.
- Proven in lab (FIX-11): inject 2026-12-07 · detect 2026-12-07 (Fail `TCP_FAIL`, Confirmed with the cause from the IIS read (administrator; the normal user: the Fails without the cause, D31); the web service caught while stopping: one 2-second wait, then fixed) · fix 2026-12-07 · verify 2026-12-07 · undo 2026-12-07 (Stop-Website (the HowToUndo, the same action as the inject), then the script again (exit code 0); a second run said nothing to do (exit 0); the web service caught while stopping: the script waited, then fixed it (exit 0); backup folders under %ProgramData% for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (Stop-Website (the printed undo, the same action as the inject), then the script again; the site state read by the product (D31) confirmed the cause; backup folder under %ProgramData% with access for Administrators and SYSTEM only; a second run said nothing to do)
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (Stop-Website (the same action as the inject), then the script again)
  - Proven in lab (BUILD-2): inject 2026-11-30 (`Default Web Site` stopped on `web01`) · detect (both accounts: Fail `TCP_FAIL` "does not accept connections on TCP 80", first cause "the listening service is stopped": right) · fix · verify (run equal to the baseline) · rollback = the inject · `web01`

```powershell
<#
Fix: the web site that serves a PKI publication folder (CRLs and CA certificates over HTTP) is stopped: the host answers, but nothing
accepts connections on TCP 80, so every HTTP CDP and AIA address on it fails (fix script RP-24).
Run ON THE WEB SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-PkiWebSite.ps1 -SiteName 'Default Web Site' -TestUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: the site (or its application pool, or the whole web service) was stopped by hand, during maintenance, or by a
port conflict at start-up. Domain clients may still fall back to LDAP, but every other client fails revocation checking, and all
clients first wait for the HTTP address to time out.
Why the fix works: starting the web service, the site and its pool lets IIS listen on port 80 again; the files never went away.
Safety: the script only starts what is stopped; it changes no setting and stops when the site does not exist. The web service, the
site and its pool, when still starting or stopping, are each given 60 seconds to settle; if one does not, nothing is changed. After a
start the script waits up to 60 seconds for each to run.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in
the backup folder the script printed).
Undo: Stop-Website -Name <site> (only for a test).
#>
[CmdletBinding()]
param(
    # The IIS web site that serves the publication folder.
    [string]$SiteName = 'Default Web Site',
    # One CRL address on that site, from the finding.
    [Parameter(Mandatory = $true)][string]$TestUrl,
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-24-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line and ends the script with its exit code; an unexpected error is reported the same way.
$changed = $false
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
Import-Module WebAdministration
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
# The state of the web service (W3SVC), the site or its pool; "Unknown" when it cannot be read.
function Get-State([string]$Kind) {
    try {
        if ($Kind -eq 'service') { return [string](Get-Service -Name W3SVC).Status }
        if ($Kind -eq 'site') { return [string](Get-WebsiteState -Name $SiteName).Value }
        return [string](Get-WebAppPoolState -Name $pool).Value
    }
    catch { return 'Unknown' }
}
# Reads the state every 2 seconds, for up to 60 seconds, until it is one of the wanted ones; returns the last state read.
function Wait-State([string]$Kind, [string[]]$Wanted) {
    $now = Get-State $Kind
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-State $Kind }
    return $now
}
function Format-Answer([int]$Code) { if ($Code -lt 0) { return 'no answer' }; return ('HTTP {0}' -f $Code) }
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { Exit-Result 1 ('Result: not fixed - no web site {0} on this server: give -SiteName, or run the script on the web server named in the finding. Nothing was changed.' -f $SiteName) }
$pool = (Get-Item "IIS:\Sites\$SiteName").applicationPool
$settled = @('Started', 'Stopped')
$svc = Wait-State 'service' @('Running', 'Stopped')
if (@('Running', 'Stopped') -notcontains $svc) { Exit-Result 1 ('Result: not fixed - the web service (W3SVC) was still not Running or Stopped after 60 seconds (state: {0}), so nothing was changed: wait a minute and run the script again.' -f $svc) }
if ($svc -eq 'Running') {
    $siteState = Wait-State 'site' $settled
    if ($settled -notcontains $siteState) { Exit-Result 1 ('Result: not fixed - the web site {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $SiteName, $siteState) }
    $poolState = Wait-State 'pool' $settled
    if ($settled -notcontains $poolState) { Exit-Result 1 ('Result: not fixed - the application pool {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $pool, $poolState) }
}
else {
    # While the web service is stopped IIS may not report the site; both are read again, and waited for, once the service runs.
    $siteState = Get-State 'site'
    $poolState = Get-State 'pool'
}
Write-Output ('Before: W3SVC {0}; site {1} {2}; pool {3} {4}; {5} -> {6}' -f $svc, $SiteName, $siteState, $pool, $poolState, $TestUrl, (Format-Answer (Get-UrlStatus $TestUrl)))
if ($svc -eq 'Running' -and $siteState -eq 'Started' -and $poolState -eq 'Started') { Exit-Result 0 'Result: nothing to do - web service, site and pool are running: the cause is elsewhere (firewall, binding, DNS).' }
# 2. Backup (a record of the state; no setting is changed).
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
('W3SVC={0}; Site {1}={2}; Pool {3}={4}' -f $svc, $SiteName, $siteState, $pool, $poolState) | Out-File (Join-Path $BackupPath 'state-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'state-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change: start what is stopped, the web service first. A start that is refused is not shown as an error: the states read below say
# what happened. The service start returns at once (Start-Service would wait without a time limit).
if ($svc -ne 'Running') {
    $changed = $true
    try { (Get-Service -Name W3SVC).Start() } catch { Write-Output 'Windows did not accept the start of the web service (W3SVC).' }
    $svc = Wait-State 'service' @('Running')
    if ($svc -ne 'Running') { Exit-Result 2 ('Result: stopped partway - after waiting 60 seconds the web service (W3SVC) is {0}, not Running: see the System log (source Service Control Manager). The state before the change is in {1}.' -f $svc, $BackupPath) }
    $poolState = Wait-State 'pool' $settled
    $siteState = Wait-State 'site' $settled
}
if ($poolState -ne 'Started') { $changed = $true; try { Start-WebAppPool -Name $pool } catch { Write-Output 'IIS did not accept the start of the application pool.' } }
if ($siteState -ne 'Started') { $changed = $true; try { Start-Website -Name $SiteName } catch { Write-Output 'IIS did not accept the start of the web site.' } }
# 4. Verify: pool and site started, and the CRL address answers 200.
$poolState = Wait-State 'pool' @('Started')
$siteState = Wait-State 'site' @('Started')
if ($siteState -ne 'Started' -or $poolState -ne 'Started') { Exit-Result 2 ('Result: stopped partway - after waiting 60 seconds the web site is {0} and the application pool is {1}: the System log (source WAS/HTTP) tells why (a port conflict, the pool''s identity). The state before the change is in {2}.' -f $siteState, $poolState, $BackupPath) }
Start-Sleep -Seconds 2
$after = Get-UrlStatus $TestUrl
Write-Output ('After: W3SVC {0}; site {1}; pool {2}; {3} -> {4}' -f (Get-State 'service'), $siteState, $poolState, $TestUrl, (Format-Answer $after))
if ($after -ne 200) { Exit-Result 2 ('Result: stopped partway - the site runs but the address does not answer 200: check the binding (port 80, host name) and the firewall. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the publication folder answers over HTTP again.'
```

### RP-25: Empty the Online Responder's response cache when it still answers "good" for a revoked certificate (`Fix-OcspStaleAnswer.ps1`)
- Offered by the product: no, under revision: Repaired in FIX-6 for AUDIT-6B A6B-12 (the CRL and the certificate's addresses are read as DER, the same in every display language; the pool must be started; the record is kept under ProgramData); its cause is confirmed by the run (F4-05). Re-proven in the lab in FIX-6. Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `ocsp-response-cache-stale`; class Repair
- Applies to:        `STALE_DATA`, category `OCSP`, topic `OCSP_REVOKED_ANSWERED_GOOD`, message like "*comes from its response cache*".
- Where to run:      On the OCSP host that answers, in an elevated Windows PowerShell 5.1 window, with the revoked certificate (public part) saved to a file: the finding names its serial number; the CA console (Revoked Certificates) can save it.
- Rights needed:     Local administrator on the OCSP host.
- Why it happens:    The Windows Online Responder signs an answer once and keeps it in a response cache inside the IIS worker process of its /ocsp application (pool OCSPISAPIAppPool), per identical request, until the answer's next update (the next update of the CRL it was built from: days or weeks). It does not drop cached answers when it loads a newer CRL, and the cache is not in the Online Responder service, so restarting the service does not clear it. Clients that ask the same question keep getting "good" for a revoked certificate.
- Why the fix works: Recycling the responder's application pool empties that cache; the next request is answered from the revocation data the responder already holds (the newest CRL), so the revoked certificate is answered "revoked".
- Safety:            The script recycles the pool only when the responder answers "good" for the certificate AND the CA's current CRL (downloaded from the certificate's own HTTP CRL addresses) lists it as revoked; otherwise it stops without a change. A recycle changes no setting. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-CertificateFile` (required): Path of the revoked certificate (.cer, public part only) that the responder still answers "good" for. · `-IssuerFile` (optional; default `''`): Path of the issuing CA's certificate; when empty, it is looked up in this computer's certificate stores. · `-ResponderUrl` (optional; default `''`): The responder address; when empty, the OCSP address in the certificate is used. · `-PoolName` (optional; default `'OCSPISAPIAppPool'`): The IIS application pool of the Online Responder (OCSPISAPIAppPool is the name setup gives it). · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-25-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the record of the answers and CRL check before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups). · `-TimeoutSeconds` (optional; default `15`): Time limit in seconds for each request.
- How to verify:     The script ends with "Result: fixed" only after the same OCSP question is answered "revoked"; a second run says "Result: nothing to do". Then check a client: certutil -verify -urlfetch <certificate> must no longer report "Verified OCSP" for it.
- How to undo:       None is needed and none is possible: the recycle only emptied a cache, which fills again with each new answer.
- Risk:              Low: it recycles one IIS application pool, which changes no setting; it acts only when the responder answers "good" for a certificate that the CA's current CRL lists as revoked.
- Restart impact:    Recycles the Online Responder application pool: about 5 seconds in the lab; OCSP requests in that moment fail and clients retry or fall back to the CRL
- Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-01 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-01 (FIX-6: the repaired script (DER reading, pool check) fixed the live fault on the OCSP host ("good" from the cache, then "revoked" after the recycle), a second run said nothing to do, and it refused a computer without an Online Responder. The product did not see the fault in FIX-6 (F6-03: the responder serves three CAs and its one request is built for another CA), so detection and the undo cycle are those of FIX-5: the cache itself cannot be put back; proven like RP-01: the fault created again (a second test certificate answered "good", then revoked and the CRL loaded by the responder), detected again, then the script again)
- Earlier sessions:
  - Proven in lab (FIX-5): inject 2026-12-01 · detect 2026-12-01 (Fail `STALE_DATA`, topic `OCSP_REVOKED_ANSWERED_GOOD` (administrator and normal user)) · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (the cache itself cannot be put back; proven like RP-01: the fault created again (a second test certificate answered "good", then revoked and the CRL loaded by the responder), detected again, then the script again)
  - BUILD-2 (2026-11-30, D1): cause proven and the repair step (recycle the responder's IIS application pool) run once by hand; the full BUILD-2 record:
    - Status:            Cause proven in the lab on 2026-11-30 (session BUILD-2, D1); the repair step (recycle the responder's IIS application
    pool) proven once; not offered as a "Copy fix script" (it is an operational step after a revocation, not a fault).
    - Symptom:           After a certificate is revoked and the CRLs are published, OCSP clients still get "good" for it; restarting the Online
    Responder service changes nothing. The product reports "answered from its response cache" (Information,
    `OCSP_CACHED_ANSWER`) when an answer was produced well before it was received.
    - Cause:             The Windows Online Responder signs an answer once and keeps it in a response cache inside the IIS worker process
    of its `/ocsp` application (pool `OCSPISAPIAppPool`), per identical request, until the answer's next update, which is
    the next update of the CA's **base** CRL (two weeks for `Example-Sub-CA`). It does not drop cached answers when it
    loads a newer CRL, and the cache is not in the Online Responder service, so a service restart does not clear it.
    Clients (CryptoAPI URL cache) also keep OCSP answers until their next update.
    - How to confirm:    (check) ask the responder about the revoked certificate and read the answer's producedAt time (`certutil -url
    <certificate>`, OCSP, or a direct request as the product makes): a "good" answer produced before the revocation is a
    cached one. (check) ask about a certificate nobody asked about before: its answer is produced now and its this-update
    is the newest CRL, which shows the responder itself has the new revocation data.
    - Exact fix steps:   1. (change) on the CA: publish the CRLs (`certutil -crl`). 2. (check) wait for the responder's CRL refresh (the
    revocation configuration's refresh setting; 15 minutes in the lab) or check as above that a new number gets fresh
    data. 3. (change) on each responder of the array: `Restart-WebAppPool -Name OCSPISAPIAppPool` (in-box
    WebAdministration module). 4. (change, optional) on clients that already asked: `certutil -urlcache * delete` in the
    user's context, or wait for the cached answer to expire.
    - Rights needed:     CA administrator (step 1); local administrator on each responder (step 3).
    - Risk and impact:   Low. The recycle drops the response cache and in-flight requests for a second; the responder answers again at once.
    - Verify:            the revoked certificate's answer is now "revoked" with a producedAt after the recycle.
    - Rollback:          none needed (no configuration changes).
    - Proven in lab:     2026-11-30 · test certificate from `Example-Sub-CA`, revoked 15:34:12Z, CRLs published · 15:47 a fresh question about
    FIX-2's revoked certificate answered "revoked" (data from the new CRL) while the test certificate still got the "good"
    answer produced at 15:34:00 · `Restart-WebAppPool OCSPISAPIAppPool` on `root-ca01` · all answers fresh, the test
    certificate "revoked" · the test certificate deleted from the client. FIX-2's observation ("good" for ten minutes
    through two service restarts) is explained: its pool-stop scenario later cleared the cache, which is why that
    certificate is answered "revoked" today. Ruled out: the client cache as the main cause (a direct request bypassing
    every client cache got the same stale answer); the 15-minute CRL refresh (the responder had the new CRL by 15:47).
    - Sources:           S54 (RFC 6960: producedAt, thisUpdate, nextUpdate), S25, S36; lab evidence above.
    - Notes:             Also found with the product's new OCSP request (D3): with the service **stopped**, the responder still answered a
    repeated request from that cache ("successful"), so the product's health request now asks about a serial number
    unique to each run. Uncached requests then get HTTP 500 or an empty HTTP 200.

```powershell
<#
Fix: an Online Responder keeps answering "good" for a certificate that its CA has revoked, because the IIS web proxy of the responder
serves a response it signed and cached before the revocation (fix script RP-25).
Run ON THE OCSP HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-OcspStaleAnswer.ps1 -CertificateFile C:\Temp\revoked.cer

Why the fault happens: the Windows Online Responder signs an answer once and keeps it in a response cache inside the IIS worker process
of its /ocsp application (pool OCSPISAPIAppPool), per identical request, until the answer's next update (the next update of the CRL it was
built from: days or weeks). It does not drop cached answers when it loads a newer CRL, and the cache is not in the Online Responder
service, so restarting the service does not clear it. Clients that ask the same question keep getting "good" for a revoked certificate.
Why the fix works: recycling the responder's application pool empties that cache; the next request is answered from the revocation data
the responder already holds (the newest CRL), so the revoked certificate is answered "revoked".
Safety: the script recycles the pool only when the responder answers "good" for the certificate AND the CA's current CRL (downloaded from
the certificate's own HTTP CRL addresses) lists it as revoked; otherwise it stops without a change. A recycle changes no setting.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: none is needed and none is possible: the recycle only emptied a cache, which fills again with each new answer. (Clients that cached
the old answer themselves keep it until it expires; certutil -urlcache * delete empties a Windows client's cache.)
#>
[CmdletBinding()]
param(
    # Path of the revoked certificate (.cer, public part only) that the responder still answers "good" for.
    [Parameter(Mandatory = $true)][string]$CertificateFile,
    # Path of the issuing CA's certificate; when empty, it is looked up in this computer's certificate stores.
    [string]$IssuerFile = '',
    # The responder address; when empty, the OCSP address in the certificate is used.
    [string]$ResponderUrl = '',
    # The IIS application pool of the Online Responder (OCSPISAPIAppPool is the name setup gives it).
    [string]$PoolName = 'OCSPISAPIAppPool',
    # Folder for the record of the answers and CRL check before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-25-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
Import-Module WebAdministration
# --- small helpers: DER encoding and reading, and plain HTTP (no proxy, no credentials) ---
function New-Der([byte]$Tag, [byte[]]$Content) {
    $n = $Content.Length
    $len = $(if ($n -lt 0x80) { [byte[]]@($n) } elseif ($n -lt 0x100) { [byte[]]@(0x81, $n) } else { [byte[]]@(0x82, [byte]($n -shr 8), [byte]($n -band 0xFF)) })
    return [byte[]](@($Tag) + $len + $Content)
}
function Read-Tlv([byte[]]$B, [int]$At) {
    $l = [int]$B[$At + 1]; $h = 2
    if ($l -ge 0x80) { $k = $l - 0x80; $l = 0; for ($i = 0; $i -lt $k; $i++) { $l = ($l * 256) + $B[$At + 2 + $i] }; $h = 2 + $k }
    return @{ Tag = $B[$At]; Start = $At + $h; End = $At + $h + $l }
}
function Get-Children([byte[]]$B, $T) { $out = @(); $p = $T.Start; while ($p -lt $T.End) { $c = Read-Tlv $B $p; $out += , $c; $p = $c.End }; return , $out }
# The URIs (GeneralName [6]) anywhere inside a DER value: the addresses of an extension, read as DER, never as formatted text (that text
# depends on the display language).
function Get-ExtensionUris([byte[]]$B) {
    $out = New-Object System.Collections.ArrayList
    $walk = { param([int]$From, [int]$To) $p = $From; while ($p -lt $To) { $x = Read-Tlv $B $p; if ($x.Tag -eq 0x86) { [void]$out.Add([Text.Encoding]::ASCII.GetString($B, $x.Start, $x.End - $x.Start)) } elseif (($x.Tag -band 0x20) -ne 0) { & $walk $x.Start $x.End }; $p = $x.End } }
    & $walk 0 $B.Length
    return $out.ToArray()
}
# The OCSP addresses of an Authority Information Access extension (access method 1.3.6.1.5.5.7.48.1).
function Get-AiaOcspUris([byte[]]$B) {
    $out = @()
    foreach ($ad in (Get-Children $B (Read-Tlv $B 0))) {
        $k = Get-Children $B $ad
        if ($k.Count -ge 2 -and $k[0].Tag -eq 0x06 -and $k[1].Tag -eq 0x86 -and [BitConverter]::ToString($B, $k[0].Start, $k[0].End - $k[0].Start) -eq '2B-06-01-05-05-07-30-01') { $out += [Text.Encoding]::ASCII.GetString($B, $k[1].Start, $k[1].End - $k[1].Start) }
    }
    return $out
}
# The serial numbers a CRL lists (hex, leading zeros removed) and its Freshest CRL (delta) addresses, read from its DER.
function Get-CrlSerials([byte[]]$B) {
    $k = Get-Children $B ((Get-Children $B (Read-Tlv $B 0))[0])
    $i = $(if ($k[0].Tag -eq 0x02) { 1 } else { 0 }) + 3
    if ($i -lt $k.Count -and ($k[$i].Tag -eq 0x17 -or $k[$i].Tag -eq 0x18)) { $i++ }
    $serials = @(); $fresh = @()
    if ($i -lt $k.Count -and $k[$i].Tag -eq 0x30) {
        foreach ($entry in (Get-Children $B $k[$i])) { $s = (Get-Children $B $entry)[0]; $serials += ([BitConverter]::ToString($B, $s.Start, $s.End - $s.Start) -replace '-', '').TrimStart('0') }
        $i++
    }
    if ($i -lt $k.Count -and $k[$i].Tag -eq 0xA0) {
        foreach ($x in (Get-Children $B ((Get-Children $B $k[$i])[0]))) {
            $p = Get-Children $B $x
            if ([BitConverter]::ToString($B, $p[0].Start, $p[0].End - $p[0].Start) -eq '55-1D-2E') { $v = $p[$p.Count - 1]; $fresh += @(Get-ExtensionUris ([byte[]]$B[$v.Start..($v.End - 1)])) }
        }
    }
    return @{ Serials = $serials; Fresh = $fresh }
}
function Invoke-Get([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    $resp = $r.GetResponse(); try { $ms = New-Object IO.MemoryStream; $resp.GetResponseStream().CopyTo($ms); return , $ms.ToArray() } finally { $resp.Close() }
}
# Asks the responder (RFC 6960 GET form, the same request a Windows client sends) and returns the answer for this certificate.
function Get-OcspAnswer($Cert, $Issuer, [string]$Url) {
    $sha1 = [Security.Cryptography.SHA1]::Create()
    $serial = $Cert.GetSerialNumber(); [array]::Reverse($serial); if ($serial[0] -ge 0x80) { $serial = [byte[]](@(0) + $serial) }
    $alg = New-Der 0x30 ([byte[]](0x06, 0x05, 0x2B, 0x0E, 0x03, 0x02, 0x1A, 0x05, 0x00))
    $certId = New-Der 0x30 ([byte[]]($alg + (New-Der 0x04 $sha1.ComputeHash($Cert.IssuerName.RawData)) + (New-Der 0x04 $sha1.ComputeHash($Issuer.PublicKey.EncodedKeyValue.RawData)) + (New-Der 0x02 $serial)))
    $req = New-Der 0x30 (New-Der 0x30 (New-Der 0x30 (New-Der 0x30 $certId)))
    $b = Invoke-Get ('{0}/{1}' -f $Url.TrimEnd('/'), [Uri]::EscapeDataString([Convert]::ToBase64String($req)))
    $top = Get-Children $b (Read-Tlv $b 0)
    $status = [int]$b[$top[0].Start]
    if ($status -ne 0) { return @{ Status = ('OCSP error status {0}' -f $status); ProducedAt = '' } }
    $basic = Read-Tlv $b (Get-Children $b (Read-Tlv $b $top[1].Start))[1].Start
    $data = (Get-Children $b $basic)[0]
    $kids = Get-Children $b $data
    $produced = @($kids | Where-Object { $_.Tag -eq 0x18 })[0]
    $responses = @($kids | Where-Object { $_.Tag -eq 0x30 })[-1]
    $single = (Get-Children $b $responses)[0]
    $tag = (Get-Children $b $single)[1].Tag
    $word = $(switch ($tag) { 0x80 { 'good' } 0xA1 { 'revoked' } 0x82 { 'unknown' } default { 'unreadable' } })
    return @{ Status = $word; ProducedAt = [Text.Encoding]::ASCII.GetString($b, $produced.Start, $produced.End - $produced.Start) }
}
# 1. Precheck (read-only).
if ($null -eq (Get-Service -Name OCSPSvc -ErrorAction SilentlyContinue)) { Exit-Result 1 'Result: not fixed - this computer has no Online Responder: run the script on the OCSP host that answers. Nothing was changed.' }
if (-not (Test-Path ('IIS:\AppPools\{0}' -f $PoolName))) { Exit-Result 1 ('Result: not fixed - no application pool {0} on this server. Nothing was changed.' -f $PoolName) }
$pool = Get-Item ('IIS:\AppPools\{0}' -f $PoolName)
if ($pool.State -ne 'Started') { Exit-Result 1 ('Result: not fixed - the pool {0} is {1}, not started: a recycle would start it; start the responder''s pool on purpose first. Nothing was changed.' -f $PoolName, $pool.State) }
$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2((Resolve-Path -LiteralPath $CertificateFile).Path)
$issuer = $null
if ($IssuerFile) { $issuer = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2((Resolve-Path -LiteralPath $IssuerFile).Path) }
else { $issuer = @(Get-ChildItem Cert:\LocalMachine\CA, Cert:\LocalMachine\Root | Where-Object { $_.Subject -eq $cert.Issuer })[0] }
if ($null -eq $issuer) { Exit-Result 1 'Result: not fixed - the issuing CA certificate was not found on this computer: give -IssuerFile. Nothing was changed.' }
$aia = ($cert.Extensions | Where-Object { $_.Oid.Value -eq '1.3.6.1.5.5.7.1.1' })
if (-not $ResponderUrl -and $aia) { $ResponderUrl = @(Get-AiaOcspUris $aia.RawData | Where-Object { $_ -match '^http://' })[0] }
if (-not $ResponderUrl) { Exit-Result 1 'Result: not fixed - the certificate names no OCSP address: give -ResponderUrl. Nothing was changed.' }
$before = Get-OcspAnswer $cert $issuer $ResponderUrl
Write-Output ('Before: {0} answers "{1}" for serial {2} (answer produced {3})' -f $ResponderUrl, $before.Status, $cert.SerialNumber, $before.ProducedAt)
if ($before.Status -ne 'good') { Exit-Result 0 ('Result: nothing to do - the responder does not answer "good" for this certificate (it answers "{0}").' -f $before.Status) }
$cdp = ($cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.31' })
$crlUrls = @(); if ($cdp) { $crlUrls = @(Get-ExtensionUris $cdp.RawData | Where-Object { $_ -match '^http://' }) }
if ($crlUrls.Count -eq 0) { Exit-Result 1 'Result: not fixed - the certificate names no HTTP CRL address, so the script cannot confirm the revocation. Nothing was changed.' }
$revokedIn = @()
$serialHex = $cert.SerialNumber.TrimStart('0')
foreach ($u in $crlUrls) {
    $crl = Get-CrlSerials (Invoke-Get $u)
    if ($crl.Serials -contains $serialHex) { $revokedIn += $u }
    foreach ($d in @($crl.Fresh | Where-Object { $_ -match '^http://' })) { if ((Get-CrlSerials (Invoke-Get $d)).Serials -contains $serialHex) { $revokedIn += $d } }
}
Write-Output ('The CA''s current CRL lists the certificate as revoked: {0}' -f $(if ($revokedIn) { $revokedIn -join ', ' } else { 'no' }))
if ($revokedIn.Count -eq 0) { Exit-Result 0 'Result: nothing to do - the CA''s current CRLs do not list this certificate as revoked, so "good" is the right answer (publish the CRL first if the revocation is new).' }
# 2. Backup (a record of the state; a recycle changes no setting).
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
('{0}: responder {1} answered "{2}" (produced {3}); revoked in: {4}' -f (Get-Date).ToUniversalTime().ToString('o'), $ResponderUrl, $before.Status, $before.ProducedAt, ($revokedIn -join ', ')) | Out-File (Join-Path $BackupPath 'answer-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'answer-before.txt'))) { Exit-Result 1 'Result: not fixed - the record could not be written; nothing was changed.' }
Write-Output ('Record written to {0}' -f $BackupPath)
# 3. Change: recycle the responder's application pool (empties its response cache).
$changed = $true
Restart-WebAppPool -Name $PoolName
Start-Sleep -Seconds 5
# 4. Verify: the same question now gets "revoked".
$after = Get-OcspAnswer $cert $issuer $ResponderUrl
Write-Output ('After: {0} answers "{1}" (answer produced {2})' -f $ResponderUrl, $after.Status, $after.ProducedAt)
if ($after.Status -ne 'revoked') { Exit-Result 2 ('Result: stopped partway - the pool was restarted (that changes no setting), but the responder still does not answer "revoked": it may not have loaded the newest CRL yet (wait for its CRL refresh interval, then run the script again), or another responder of the array answered. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the responder answers "revoked" for the certificate.'
```
## FIX-4 (2026-12-01): new fix scripts for rows of the coverage table that had nothing yet (FIX-MODE section 11)

### RP-26: Let the CA write the SID security extension again (ESC16) (`Fix-CaSidExtension.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ca-esc16-sid-extension-disabled`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-esc16-sid-extension-disabled`; class Repair
- Applies to:        `CONFIG_RISK`, topic `ESC16`.
- Where to run:      On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the CA host.
- Why it happens:    The OID was added to the list by hand, usually to work around clients or devices that failed on the new extension after the May 2022 update, and never removed. Without the extension, domain controllers in full enforcement mode reject the certificates for sign-in, and in compatibility mode they fall back to weak name mapping, which is what ESC16 abuses.
- Why the fix works: Removing exactly that OID from DisableExtensionList makes the CA write the SID extension again into certificates it issues from now on; the other entries of the list stay as they are. Certificates issued before keep lacking it until they are renewed.
- Safety:            The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). The script changes nothing when the OID is not in the list, and it removes only that one entry. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-26-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the backup of the CA's policy-module registry key (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after its own check passes (the OID is gone from DisableExtensionList, the other entries are unchanged and CertSvc runs); a second run says "Result: nothing to do". Then run the health check as an administrator: the finding "leaves the security identifier (SID) extension out of every certificate it issues" is gone.
- How to undo:       Run the line the script printed after "Undo:". It puts the saved value back and restarts Certificate Services.
- Risk:              Medium: the CA restarts, and a client or device that failed on the SID extension (the reason it was disabled) may fail again with new certificates; test such devices first.
- Restart impact:    Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after a restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Finding with the confirmed cause in the administrator run, old and new build (a standard user gets "needs rights" for CA-side settings)) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (on the sub CA host: refused with exit code 1 and nothing changed on a computer without Certificate Services (and, for RP-09, for a default administrator and while the CA was stopped); fixed (exit 0) with the new restart (stop, start, then the CA asked every 2 seconds until it answered); the printed undo line run (exit 0, "The CA answers again."), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); every CA-side value equal to the saved baseline, Certificate Services running; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run (reg import of the backup, CertSvc restarted), the fault back, then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; refused: a stopped CA, a host without Certificate Services, a second run)
  - Proven in lab (FIX-4): inject 2026-12-01 · detect 2026-12-01 (Warning `CONFIG_RISK`, topic `ESC16` (administrator)) · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (reg import of the script backup and a CertSvc restart: the OID is back in the list; the script again)

```powershell
<#
Fix: the CA leaves the security identifier (SID) extension (1.3.6.1.4.1.311.25.2) out of every certificate it issues, because the OID is
in the policy module's DisableExtensionList (the "ESC16" pattern) (fix script RP-26).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator (and CA administrator). Restarts Certificate
Services (about a second).
Example: .\Fix-CaSidExtension.ps1

Why the fault happens: the OID was added to the list by hand, usually to work around clients or devices that failed on the new extension
after the May 2022 update, and never removed. Without the extension, domain controllers in full enforcement mode reject the certificates
for sign-in, and in compatibility mode they fall back to weak name mapping, which is what ESC16 abuses.
Why the fix works: removing exactly that OID from DisableExtensionList makes the CA write the SID extension again into certificates it
issues from now on; the other entries of the list stay as they are. Certificates issued before keep lacking it until they are renewed.
Safety: the script changes nothing when the OID is not in the list, and it removes only that one entry.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the value before the change, and the printed undo line writes it back and restarts Certificate Services).
Undo: the script prints the exact command at the end ("Undo: ..."): it puts the saved value back and restarts Certificate Services.
#>
[CmdletBinding()]
param(
    # Folder for the backup of the CA's policy-module registry key (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-26-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# Certificate Services: its state is read every 2 seconds for up to 60 seconds; after a restart the CA itself is asked every 2 seconds for
# up to 60 seconds (it answers a second or two after the service reports Running).
function Get-SvcState { try { return [string](Get-Service -Name CertSvc).Status } catch { return 'Unknown' } }
function Wait-SvcState([string[]]$Wanted) {
    $now = Get-SvcState
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-SvcState }
    return $now
}
function Wait-CaAnswer {
    $caName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
    for ($i = 0; $i -lt 30; $i++) {
        if ($i -gt 0) { Start-Sleep -Seconds 2 }
        certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $caName) -ping 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    return $false
}
function Restart-CaService {
    try { (Get-Service -Name CertSvc).Stop() } catch { }
    $now = Wait-SvcState @('Stopped')
    if ($now -ne 'Stopped') { return ('Certificate Services did not stop within 60 seconds (state: {0}).' -f $now) }
    try { (Get-Service -Name CertSvc).Start() } catch { }
    $now = Wait-SvcState @('Running')
    if ($now -ne 'Running') { return ('Certificate Services is {0}, not Running, 60 seconds after the start; see the Application log (source CertificationAuthority).' -f $now) }
    if (-not (Wait-CaAnswer)) { return 'Certificate Services runs but the CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).' }
    return ''
}
$oid = '1.3.6.1.4.1.311.25.2'
$svc = Get-Service -Name CertSvc -ErrorAction SilentlyContinue
if ($null -eq $svc) { Exit-Result 1 'Result: not fixed - this computer has no Certificate Services: run the script on the CA host named in the finding. Nothing was changed.' }
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): this script restarts it, which would start a CA that may be stopped on purpose. Start the CA first if it should run, then run the script again. Nothing was changed.' -f $svcState) }
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$pk = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}\PolicyModules\CertificateAuthority_MicrosoftDefault.Policy' -f $ca
$active = [string](Get-ItemProperty ('HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}\PolicyModules' -f $ca)).Active
if ($active -ne 'CertificateAuthority_MicrosoftDefault.Policy') { Exit-Result 1 ('Result: not fixed - the active policy module of this CA is {0}, which is not the Microsoft default policy module this script changes. Nothing was changed.' -f $active) }
# 1. Precheck (read-only).
$list = @((Get-ItemProperty $pk).DisableExtensionList | Where-Object { $_ })
Write-Output ('Before: DisableExtensionList = [{0}]' -f ($list -join ', '))
if (@($list | Where-Object { ([string]$_).Trim() -eq $oid }).Count -eq 0) { Exit-Result 0 'Result: nothing to do - the SID extension is not disabled.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$pkReg = $pk -replace '^HKLM:\\', 'HKLM\'
reg.exe export $pkReg (Join-Path $BackupPath 'policy-before.reg') /y | Out-Null
if (-not (Test-Path (Join-Path $BackupPath 'policy-before.reg'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = 'Undo: reg.exe import "{0}"; Restart-Service -Name CertSvc; $ok = $false; for ($i = 0; $i -lt 30 -and -not $ok; $i++) {{ Start-Sleep -Seconds 2; certutil -config (''{{0}}\{{1}}'' -f $env:COMPUTERNAME, (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'').Active) -ping 2>&1 | Out-Null; $ok = ($LASTEXITCODE -eq 0) }}; if ($ok) {{ ''The CA answers again.'' }} else {{ ''The CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).'' }}' -f (Join-Path $BackupPath 'policy-before.reg')
# 3. Change: remove that one OID (certutil writes the list the CA reads), then restart the CA so it reads its policy again.
$changed = $true
certutil -setreg policy\DisableExtensionList -$oid | Out-Null
$restartProblem = Restart-CaService
if ($restartProblem) { Exit-Result 2 ('Result: stopped partway - the change is made, but {0} The state before the change is in {1}.' -f $restartProblem, $BackupPath) }
# 4. Verify.
$now = @((Get-ItemProperty $pk).DisableExtensionList | Where-Object { $_ })
Write-Output ('After: DisableExtensionList = [{0}]; CertSvc {1}' -f ($now -join ', '), (Get-Service CertSvc).Status)
if (@($now | Where-Object { ([string]$_).Trim() -eq $oid }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - the OID is still in the list. The state before the change is in {0}.' -f $BackupPath) }
if (@($list | Where-Object { ([string]$_).Trim() -ne $oid -and $now -notcontains $_ }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - another entry of the list is missing now: restore the backup and check by hand. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the CA writes the SID extension into the certificates it issues from now on.'
```

## BUILD-3 (2026-12-01 to 2026-12-02): fix scripts for the enrollment web services (CES/CEP), their account, their CA and template publication

Proven in session BUILD-3 Part D on the build of `docs/LAB-BUILD.md` section 9 (`cepces01`, alias `enroll.corp.example.test`, account `svc-cepces`, CA `Example-Sub-CA2` on `sub-ca02`), with the NIGHT-1 procedure: write-ahead ledger, inject, check on the server, product runs as `CORP\std-user` and `CORP\pki-admin`, the script, the script again ("nothing to do"), the undo, the script again, a final run equal to the baseline. Results per scenario: `docs/SCENARIOS.md` section 3.7.

### RP-28: Start the application pools and web site of the enrollment web services (CES/CEP) (`Fix-EnrollmentWebPools.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ces-pool-stopped`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ces-pool-stopped`; class Repair
- Applies to:        `HTTP_500`, topic `CES_CEP_ENDPOINT_FAIL`, message like "*503*"; or category `CES`, topic `CES_CEP_ENDPOINT_FAIL`, message like "*does not accept connections on TCP 443*".
- Where to run:      On the CES/CEP server named in the finding, in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the CES/CEP server.
- Why it happens:    A pool or the site was stopped by hand, or IIS disabled a pool after repeated failures, typically because its identity cannot sign in: the account was disabled or locked out, or its password was changed in Active Directory but not in IIS.
- Why the fix works: Starting the site and the pools lets IIS load the CEP and CES applications again; giving the pools the account's current password (-PoolCredential) lets them sign in. A disabled or locked-out identity is refused: enabling it is a directory change, made by hand (see the finding about the account).
- Safety:            It only starts what is stopped (and, with -PoolCredential, stores the given password for pools that already run as that account), writes its backup (a copy of the IIS configuration) first and refuses when the identity is disabled or locked out. The site and each pool, when still starting or stopping, get 60 seconds to settle; otherwise nothing is changed. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-PoolName` (optional; default `@('WSEnrollmentServer', 'WSEnrollmentPolicyServer')`): The application pools of CES and CEP (the names their setup gives them); a pool that does not exist here is skipped. · `-SiteName` (optional; default `'Default Web Site'`): The IIS web site that hosts the CES and CEP applications. · `-HostName` (optional; default `([Net.Dns]::GetHostEntry([string]$env:COMPUTERNAME).HostName)`): The name in the CES/CEP addresses that the TLS certificate of this server covers (used for the local test requests). · `-PoolCredential` (optional): Only when the identity's password was changed in Active Directory: a credential object with the account and its current password. · `-PurgeKerberosTickets` (optional): Switch: after a change to the identity's delegation or service names, empty the Kerberos ticket caches of its logon sessions on this server. · `-Recycle` (optional): Switch: restart running pools too (after a change on the CA that a renewal-only CES read at its start). · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-28-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the copy of the IIS configuration and the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups). · `-TimeoutSeconds` (optional; default `20`): Time limit in seconds for each local test request.
- How to verify:     The script ends with "Result: fixed" only after every CES and CEP address of the site answers without a server error (400, 401 or 403 are the normal answers to an unsigned request); a second run says "Result: nothing to do". Then run the health check: the HTTP 503 Fails (or "does not accept connections on TCP 443") of the CES addresses and the CEP Warning are gone.
- How to undo:       Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test). After -PoolCredential the old identity settings are in the copy of applicationHost.config in the backup folder; copying that file back puts back all of IIS's configuration (a last resort).
- Risk:              Low: it starts what is stopped; with -PoolCredential or -Recycle it restarts the pools (a few seconds).
- Restart impact:    None: what it starts was not running. With -PoolCredential or -Recycle it restarts both pools: about 5 seconds in the lab; a request in that moment gets HTTP 503 and is retried by the client.
- Proven in lab (FIX-13): inject 2026-12-09 · detect 2026-12-09 (3 Fails `HTTP_500` (HTTP 503 from HTTP.sys), Confirmed with the cause (administrator and normal user; the FIX-12 build the same)) · fix 2026-12-09 · verify 2026-12-09 · undo 2026-12-09 (Stop-WebAppPool (the HowToUndo, the same action as the inject), then the script again (exit 0); a second run said nothing to do (exit 0); backup only in its folder under %ProgramData% (a copy of applicationHost.config and the state before) for Administrators and SYSTEM only; nothing new in IIS's own backup store after any run)
- Earlier sessions:
  - Proven in lab (FIX-11): inject 2026-12-07 · detect 2026-12-07 (3 Fails `HTTP_500` (HTTP 503 from HTTP.sys), Confirmed with the cause (administrator and normal user)) · fix 2026-12-07 · verify 2026-12-07 · undo 2026-12-07 (Stop-WebAppPool (the HowToUndo, the same action as the inject), then the script again (exit code 0); a second run said nothing to do (exit 0); the pool caught while stopping: the script waited, then fixed it (exit 0); backup folders under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (Stop-WebAppPool (the HowToUndo, the same action as the inject), then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (BUILD-3): inject 2026-12-01 · detect 2026-12-01 · fix 2026-12-01 · verify 2026-12-01 · undo 2026-12-01 (the CEP pool stopped as a second fault (the same kind of action as the inject), then the script again; later the site stopped (D2), the identity disabled (D7a) and its password out of step (D7b, with -PoolCredential), each fixed by the script)

```powershell
<#
Fix: the application pool of the certificate enrollment web services (WSEnrollmentServer for CES, WSEnrollmentPolicyServer for CEP) or
the web site that hosts them is stopped, or a pool cannot start because its identity's password is out of step, so their addresses
answer HTTP 503 or nothing and clients cannot get policies or certificates (fix script RP-28).
Run ON THE CES/CEP SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-EnrollmentWebPools.ps1
Example after a password change of the service account: .\Fix-EnrollmentWebPools.ps1 -PoolCredential $cred   (a credential object for CORP\svc-cepces with its new password)

Why the fault happens: a pool or the site was stopped by hand, or IIS disabled a pool after repeated failures (rapid-fail protection),
typically because its identity cannot sign in: the account was disabled or locked out, or its password was changed in Active
Directory but not in IIS.
Why the fix works: starting the site and the pools lets IIS load the CEP and CES applications again; giving the pools the account's
current password lets them sign in. A disabled or locked-out account is refused here: enabling it is a directory change for a domain
administrator, and the script says so.
Safety: the script only starts what is stopped and, with -PoolCredential, stores the given password for pools that already run as that
account. It changes no other setting, writes its backup first, and refuses when the identity is disabled or locked out.
The site and each pool, when still starting or stopping, are given 60 seconds to settle; if one does not, nothing is changed. After a
start or restart the script waits up to 60 seconds for each to be Started.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in
the backup folder the script printed).
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-28-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the IIS configuration (applicationHost.config, which holds each pool's identity) and the state before the change;
nothing is written to IIS's own backup store.
Undo: Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test). After -PoolCredential the old identity settings are in
the copy of applicationHost.config in the backup folder; copying that file back puts back all of IIS's configuration (a last resort).
#>
[CmdletBinding()]
param(
    # The application pools of CES and CEP (the names their setup gives them); a pool that does not exist here is skipped.
    [string[]]$PoolName = @('WSEnrollmentServer', 'WSEnrollmentPolicyServer'),
    # The IIS web site that hosts the CES and CEP applications.
    [string]$SiteName = 'Default Web Site',
    # The name in the CES/CEP addresses that the TLS certificate of this server covers (used for the local test requests).
    [string]$HostName = ([Net.Dns]::GetHostEntry([string]$env:COMPUTERNAME).HostName),
    # Only when the identity's password was changed in Active Directory: the account and its current password.
    [pscredential]$PoolCredential,
    # After a change to the identity's delegation or service names: empty the Kerberos ticket caches of its logon sessions on this server
    # (they survive pool recycles and keep tickets issued before the change for up to 10 hours).
    [switch]$PurgeKerberosTickets,
    # Restart running pools too (after a change on the CA that a renewal-only CES read at its start, such as the renew-on-behalf-of flag).
    [switch]$Recycle,
    # Folder for the copy of the IIS configuration and the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-28-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each local test request.
    [int]$TimeoutSeconds = 20
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line and ends the script with its exit code; an unexpected error is reported the same way.
$changed = $false
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
Import-Module WebAdministration
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
function Get-AccountState([string]$Name) {
    # Read-only directory lookup of a DOMAIN\user identity: enabled, locked out.
    $sam = ($Name -split '\\')[-1]
    try {
        $s = New-Object DirectoryServices.DirectorySearcher(('(&(objectCategory=person)(sAMAccountName={0}))' -f $sam))
        [void]$s.PropertiesToLoad.Add('userAccountControl'); [void]$s.PropertiesToLoad.Add('distinguishedName')
        $r = $s.FindOne(); if ($null -eq $r) { return 'not found' }
        $e = $r.GetDirectoryEntry(); $e.RefreshCache(@('msDS-User-Account-Control-Computed'))
        if (([int]$r.Properties['useraccountcontrol'][0] -band 2) -ne 0) { return 'disabled' }
        if (([int]$e.Properties['msDS-User-Account-Control-Computed'].Value -band 0x10) -ne 0) { return 'locked out' }
        return 'enabled'
    }
    catch { return ('not checked ({0})' -f $_.Exception.Message.Trim()) }
}
function Get-IisState([string]$Kind, [string]$Name) {
    try { if ($Kind -eq 'pool') { return [string](Get-WebAppPoolState -Name $Name).Value }; return [string](Get-WebsiteState -Name $Name).Value }
    catch { return 'Unknown' }
}
# Reads the state every 2 seconds, for up to 60 seconds, until it is one of the wanted ones; returns the last state read.
function Wait-IisState([string]$Kind, [string]$Name, [string[]]$Wanted) {
    $now = Get-IisState $Kind $Name
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-IisState $Kind $Name }
    return $now
}
function Format-Answer([int]$Code) { if ($Code -lt 0) { return 'no answer' }; return ('HTTP {0}' -f $Code) }
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { Exit-Result 1 ('Result: not fixed - no web site {0} on this server: run the script on the CES/CEP server, or give -SiteName. Nothing was changed.' -f $SiteName) }
$pools = @($PoolName | Where-Object { Test-Path ('IIS:\AppPools\{0}' -f $_) })
if ($pools.Count -eq 0) { Exit-Result 1 ('Result: not fixed - none of the pools {0} exists on this server: run the script on the CES/CEP server, or give -PoolName. Nothing was changed.' -f ($PoolName -join ', ')) }
$apps = @(Get-WebApplication -Site $SiteName | Where-Object { $pools -contains $_.applicationPool })
$urls = @($apps | ForEach-Object { $kind = $(if ($_.applicationPool -eq 'WSEnrollmentPolicyServer') { 'CEP' } else { 'CES' }); 'https://{0}{1}/service.svc/{2}' -f $HostName, $_.path, $kind })
$settled = @('Started', 'Stopped')
$site = Wait-IisState 'site' $SiteName $settled
if ($settled -notcontains $site) { Exit-Result 1 ('Result: not fixed - the web site {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $SiteName, $site) }
$state = @{}
foreach ($p in $pools) {
    $state[$p] = Wait-IisState 'pool' $p $settled
    if ($settled -notcontains $state[$p]) { Exit-Result 1 ('Result: not fixed - the application pool {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $p, $state[$p]) }
}
$codes = @{}; foreach ($u in $urls) { $codes[$u] = Get-UrlStatus $u }
Write-Output ('Before: site {0} {1}; {2}' -f $SiteName, $site, (($pools | ForEach-Object { '{0} {1}' -f $_, $state[$_] }) -join '; '))
foreach ($u in $urls) { Write-Output ('  {0} -> {1}' -f $u, (Format-Answer $codes[$u])) }
$bad = @($urls | Where-Object { $codes[$_] -lt 0 -or $codes[$_] -ge 500 })
if ($site -eq 'Started' -and @($pools | Where-Object { $state[$_] -ne 'Started' }).Count -eq 0 -and $bad.Count -eq 0 -and -not $PoolCredential -and -not $PurgeKerberosTickets -and -not $Recycle) {
    Exit-Result 0 'Result: nothing to do - the site and the pools run and every address answers (400, 401 or 403 are the normal answers to an unsigned request).'
}
foreach ($p in $pools) {
    $pm = Get-ItemProperty ('IIS:\AppPools\{0}' -f $p) -Name processModel
    if ($pm.identityType -eq 'SpecificUser') {
        $st = Get-AccountState $pm.userName
        Write-Output ('Pool {0} runs as {1}: account {2}' -f $p, $pm.userName, $st)
        if ($st -in @('disabled', 'locked out')) { Exit-Result 1 ('Result: not fixed - the identity {0} of pool {1} is {2}: a domain administrator must enable or unlock it first (Active Directory Users and Computers), then run this script again. Nothing was changed.' -f $pm.userName, $p, $st) }
    }
}
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -LiteralPath (Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config') -Destination $BackupPath
(@("Site $SiteName=$site") + @($pools | ForEach-Object { '{0}={1}' -f $_, $state[$_] })) | Out-File (Join-Path $BackupPath 'state-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'state-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change. A start or restart that IIS refuses is not shown as an error: the states read below say what happened.
if ($PoolCredential) {
    foreach ($p in $pools) {
        $pm = Get-ItemProperty ('IIS:\AppPools\{0}' -f $p) -Name processModel
        if ($pm.identityType -eq 'SpecificUser' -and $pm.userName -eq $PoolCredential.UserName) {
            $changed = $true
            Set-ItemProperty ('IIS:\AppPools\{0}' -f $p) -Name processModel -Value @{ userName = $PoolCredential.UserName; password = $PoolCredential.GetNetworkCredential().Password; identityType = 3 }
            Write-Output ('Pool {0}: stored the new password of {1}' -f $p, $PoolCredential.UserName)
        }
    }
}
if ($PurgeKerberosTickets) {
    $ids = @($pools | ForEach-Object { (Get-ItemProperty ('IIS:\AppPools\{0}' -f $_) -Name processModel) } | Where-Object { $_.identityType -eq 'SpecificUser' } | ForEach-Object { $_.userName } | Select-Object -Unique)
    foreach ($id in $ids) {
        foreach ($l in @(klist sessions | Where-Object { $_ -match ([regex]::Escape($id) + '\s') })) {
            if ($l -match ' 0:(0x[0-9a-fA-F]+) ') { $changed = $true; $null = klist -li $Matches[1] purge; Write-Output ('Kerberos tickets purged for {0} (logon session {1})' -f $id, $Matches[1]) }
        }
    }
}
if ($site -ne 'Started') { $changed = $true; try { Start-Website -Name $SiteName } catch { Write-Output 'IIS did not accept the start of the web site.' } }
foreach ($p in $pools) {
    if ($state[$p] -eq 'Started') {
        if ($PoolCredential -or $Recycle) { $changed = $true; try { Restart-WebAppPool -Name $p; Write-Output ('Pool {0} recycled' -f $p) } catch { Write-Output ('IIS did not accept the restart of pool {0}.' -f $p) } }
    }
    else { $changed = $true; try { Start-WebAppPool -Name $p } catch { Write-Output ('IIS did not accept the start of pool {0}.' -f $p) } }
}
# 4. Verify: site and pools run, and every address answers without a server error.
$site = Wait-IisState 'site' $SiteName @('Started')
foreach ($p in $pools) { $state[$p] = Wait-IisState 'pool' $p @('Started') }
$down = @($pools | Where-Object { $state[$_] -ne 'Started' } | ForEach-Object { '{0} {1}' -f $_, $state[$_] })
Write-Output ('After: site {0}; {1}' -f $site, (($pools | ForEach-Object { '{0} {1}' -f $_, $state[$_] }) -join '; '))
$undoText = $(if ($changed) { ' The state before the change is in {0}.' -f $BackupPath } else { ' Nothing was changed.' })
if ($site -ne 'Started' -or $down.Count -gt 0) {
    Exit-Result $(if ($changed) { 2 } else { 1 }) ('Result: {0} - after waiting 60 seconds the web site is {1} and not every pool is Started ({2}): look at the System log (source WAS: 5021 identity invalid, 5059 pool disabled) and the pool identity.{3}' -f $(if ($changed) { 'stopped partway' } else { 'not fixed' }), $site, $(if ($down.Count -gt 0) { $down -join '; ' } else { 'pools Started' }), $undoText)
}
Start-Sleep -Seconds 5
$after = @($urls | ForEach-Object { [pscustomobject]@{ Url = $_; Code = (Get-UrlStatus $_) } })
foreach ($a in $after) { Write-Output ('  {0} -> {1}' -f $a.Url, (Format-Answer $a.Code)) }
$still = @($after | Where-Object { $_.Code -lt 0 -or $_.Code -ge 500 })
if ($still.Count -gt 0) {
    Exit-Result $(if ($changed) { 2 } else { 1 }) ('Result: {0} - {1} address(es) still fail although the site and the pools run: look at the System log (source WAS: 5021 identity invalid, 5059 pool disabled) and the pool identity.{2}' -f $(if ($changed) { 'stopped partway' } else { 'not fixed' }), $still.Count, $undoText)
}
Exit-Result 0 'Result: fixed - the enrollment web services answer again.'
```

### RP-29: Register the Kerberos service name (SPN) of the enrollment web services on their account (`Fix-EnrollmentWebSpn.ps1`)
- Offered by the product: no, under revision: Repaired in FIX-6 for AUDIT-6B A6B-16 (the unproven -RemoveFrom branch is gone: a name held by another account is refused; an undo command is printed; the backup is kept under ProgramData); its cause is confirmed by the run's forest-wide SPN search. Rebuilt in FIX-8 for VERIFY-1 V1-04: it reads on the CES server the identity the CES and CEP application pools run as and refuses any other account. Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5; D33). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `ces-spn-missing`; class Repair
- Applies to:        topic `CES_SPN_MISSING`.
- Where to run:      On a domain-joined management computer that can reach the CES server over Windows PowerShell remoting (WinRM), in Windows PowerShell 5.1, as that account.
- Rights needed:     Domain administrator (or an account allowed to write servicePrincipalName on the accounts involved), and administrator on the CES server for the read of the application pool identity.
- Why it happens:    The SPN was never registered on the account that runs the application pools, was removed by a clean-up, or was registered again on another account without removing it from the first.
- Why the fix works: Clients ask a domain controller for a ticket to HTTP/<host name in the address>; with exactly one owner, the one whose key the application pools use, the ticket can be issued and read.
- Safety:            It reads on the CES server, over Windows PowerShell remoting, only the identity of the application pools that serve the CES and CEP applications (never their password) and refuses unless every one of them runs as the account given (compared by SID): a pool that runs as the computer, another account, or an identity it cannot read stops it before any change. It searches the whole forest first (global catalog) and refuses when the service account does not exist or another account already holds the name (a duplicate or a computer name is for a person to resolve). It exports the account's SPN list before the change and adds only this one name. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-HostName` (required): The host name in the CES/CEP addresses (the alias clients use), from the finding. · `-ServiceAccount` (required): The sAMAccountName of the account that runs the CES and CEP application pools (IIS Manager > Application Pools > Identity on the CES server). · `-CesServer` (required): The computer name of the CES server (the server whose IIS runs the CES and CEP applications), for example ces01.corp.example.test. The script reads there which account the application pools run as. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-29-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the export of the SPN lists before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when the global catalog shows exactly one owner, the service account; a second run says "Result: nothing to do". Then run the health check: "No account in Active Directory holds the service name" is gone and the CES service-account finding passes.
- How to undo:       Run the line the script printed after "Undo:": it removes the name it added from the service account.
- Risk:              Low: it adds one service name to the account that runs the service, and only when no account in the forest holds it; it never removes a name.
- Restart impact:    None: clients pick up the change with their next Kerberos ticket (klist purge on a test client shows it at once).
- Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run, the fault back, then the script again; a second run said nothing to do; refused: an existing account the application pools do not run as, and a server without CES; nothing changed by a refusal; backup folder under %ProgramData% for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back and detected again, then the script again; a second run said nothing to do; refused: an account that does not exist, and a name already held by another account (a CA host's own HOST/ name); nothing changed by a refusal)
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Warning `NOT_CONFIGURED`, topic `CES_SPN_MISSING` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (the SPN removed again (the same action as the inject), then the script again; a duplicate could not be injected (the directory refuses a second owner: SPN uniqueness))

```powershell
<#
Fix: the Kerberos service name HTTP/<host> of a certificate enrollment web service (CES/CEP) is missing, or registered on two accounts,
so Kerberos sign-in to its address fails (fix script RP-29).
Run on a domain-joined management computer that can reach the CES server over Windows PowerShell remoting, in Windows PowerShell 5.1,
as a domain administrator (or an account allowed to write servicePrincipalName on both accounts) who is administrator on the CES server.
Example (missing): .\Fix-EnrollmentWebSpn.ps1 -HostName enroll.corp.example.test -ServiceAccount svc-cepces -CesServer ces01.corp.example.test

Why the fault happens: the SPN was never registered on the account that runs the application pools, was removed by a clean-up, or was
registered again on another account (a test account, a new service account) without removing it from the first one.
Why the fix works: clients ask a domain controller for a ticket to HTTP/<host name in the address>; with exactly one owner, the one whose
key the application pools use, the ticket can be issued and read.
Safety: the script reads on the CES server only the identity of the application pools that serve the CES and CEP applications (never a
password) and refuses unless every one of them runs as the account given, compared by SID. It searches the whole forest first (global
catalog) and refuses when the service account does not exist or another account already holds the name (a duplicate or a computer name
is for a person to resolve: it never removes a name). It exports the account's SPN list before the change and adds only this one name.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it removes the name it added.
#>
[CmdletBinding()]
param(
    # The host name in the CES/CEP addresses (the alias clients use), for example enroll.corp.example.test.
    [Parameter(Mandatory = $true)][string]$HostName,
    # The sAMAccountName of the account that runs the CES and CEP application pools.
    [Parameter(Mandatory = $true)][string]$ServiceAccount,
    # The computer name of the CES server, where the script reads which account the application pools run as.
    [Parameter(Mandatory = $true)][string]$CesServer,
    # Folder for the export of the SPN list before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-29-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$spn = 'HTTP/{0}' -f $HostName.ToLowerInvariant()
# Every account in the forest (global catalog) that holds one of the names.
function Find-Owner([string[]]$Names) {
    $gc = New-Object DirectoryServices.DirectoryEntry('GC:')
    $root = $null; foreach ($c in $gc.Children) { $root = $c }
    $f = '(|{0})' -f (($Names | ForEach-Object { '(servicePrincipalName={0})' -f $_ }) -join '')
    $s = New-Object DirectoryServices.DirectorySearcher($root, $f)
    [void]$s.PropertiesToLoad.Add('sAMAccountName'); [void]$s.PropertiesToLoad.Add('distinguishedName')
    @($s.FindAll() | ForEach-Object { [pscustomobject]@{ Sam = [string]$_.Properties['samaccountname'][0]; DN = [string]$_.Properties['distinguishedname'][0] } })
}
function Get-Account([string]$Sam) {
    $s = New-Object DirectoryServices.DirectorySearcher(('(sAMAccountName={0})' -f ($Sam -replace '([\\*()])', '\$1')))
    $r = $s.FindOne(); if ($null -eq $r) { return $null }; return $r.GetDirectoryEntry()
}
# 1. Precheck (read-only).
$svc = Get-Account $ServiceAccount
if ($null -eq $svc) { Exit-Result 1 ('Result: not fixed - no account {0} in this domain: give the account that runs the application pools. Nothing was changed.' -f $ServiceAccount) }
# The account must be the one the CES and CEP application pools run as: Kerberos uses that account's key, so the name
# on any other account would not help. Read on the CES server: the identity type and user name of each pool that serves a CES or CEP
# application, nothing else (no password).
try {
    $poolIds = @(Invoke-Command -ComputerName $CesServer -ErrorAction Stop -ScriptBlock {
            Import-Module WebAdministration -ErrorAction Stop
            $names = @(Get-WebApplication | Where-Object { [string]$_.path -match '_CE[SP]_' } | ForEach-Object { [string]$_.applicationPool } | Select-Object -Unique)
            foreach ($n in $names) {
                $pm = Get-ItemProperty ('IIS:\AppPools\{0}' -f $n) -Name processModel
                [pscustomobject]@{ Pool = $n; IdentityType = [string]$pm.identityType; UserName = [string]$pm.userName }
            }
        })
}
catch { Exit-Result 1 ('Result: not fixed - the identity of the application pools on {0} could not be read ({1}): run the script where it reaches that server as an administrator, or check the pools by hand. Nothing was changed.' -f $CesServer, $_.Exception.Message) }
if ($poolIds.Count -eq 0) { Exit-Result 1 ('Result: not fixed - {0} has no CES or CEP application in IIS: give the CES server. Nothing was changed.' -f $CesServer) }
$asComputer = @($poolIds | Where-Object { $_.IdentityType -ne 'SpecificUser' })
if ($asComputer.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the application pool(s) {0} on {1} run as the computer ({2}): Kerberos then uses the computer account of {1}, and the name belongs on it, not on {3}. Nothing was changed.' -f (($asComputer | ForEach-Object { $_.Pool }) -join ', '), $CesServer, (($asComputer | ForEach-Object { $_.IdentityType } | Select-Object -Unique) -join ', '), $ServiceAccount) }
$svcSid = New-Object System.Security.Principal.SecurityIdentifier(([byte[]]$svc.Properties['objectSid'][0]), 0)
foreach ($p in $poolIds) {
    try { $poolSid = (New-Object System.Security.Principal.NTAccount($p.UserName)).Translate([System.Security.Principal.SecurityIdentifier]) }
    catch { Exit-Result 1 ('Result: not fixed - the account {0} of the application pool {1} could not be found: check the pool identity. Nothing was changed.' -f $p.UserName, $p.Pool) }
    if ($poolSid.Value -ne $svcSid.Value) { Exit-Result 1 ('Result: not fixed - the application pool {0} on {1} runs as {2}, not {3}: give the account the pools run as. Nothing was changed.' -f $p.Pool, $CesServer, $p.UserName, $ServiceAccount) }
}
Write-Output ('Pools: {0} on {1} run as {2} (the account given)' -f (($poolIds | ForEach-Object { $_.Pool }) -join ', '), $CesServer, $ServiceAccount)
$owners = @(Find-Owner @($spn, ('HOST/{0}' -f $HostName.ToLowerInvariant())))
Write-Output ('Before: {0} (or HOST/{1}) is held by: {2}' -f $spn, $HostName, $(if ($owners.Count) { ($owners | ForEach-Object { $_.Sam }) -join ', ' } else { 'nobody' }))
$others = @($owners | Where-Object { $_.Sam -ne $ServiceAccount })
# A name held by another account is a duplicate or a computer name: which account really runs the service is for a person to decide.
if ($others.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the name is already held by {0}: find out which account really runs the service and resolve it by hand; this script never removes a name. Nothing was changed.' -f (($others | ForEach-Object { $_.Sam }) -join ', ')) }
if (@($owners | Where-Object { $_.Sam -eq $ServiceAccount }).Count -gt 0) { Exit-Result 0 ('Result: nothing to do - {0} belongs to {1} only.' -f $spn, $ServiceAccount) }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
@($svc.Properties['servicePrincipalName']) | Out-File (Join-Path $BackupPath ('spn-{0}.txt' -f $ServiceAccount))
if (-not (Test-Path (Join-Path $BackupPath ('spn-{0}.txt' -f $ServiceAccount)))) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: the SPN list of {0} in {1}' -f $ServiceAccount, $BackupPath)
$dn = [string]$svc.Properties['distinguishedName'][0]
$undo = "Undo: `$e = [adsi]'LDAP://{0}'; [void]`$e.Properties['servicePrincipalName'].Remove('{1}'); `$e.CommitChanges()" -f ($dn -replace "'", "''"), $spn
# 3. Change: add the one name to the service account.
$changed = $true
$svc.Properties['servicePrincipalName'].Add($spn) | Out-Null; $svc.CommitChanges()
Write-Output ('Added {0} to {1}' -f $spn, $ServiceAccount)
# 4. Verify (the global catalog may take a few seconds to show the change).
$ok = $false
for ($i = 0; $i -lt 12 -and -not $ok; $i++) { Start-Sleep -Seconds 5; $now = @(Find-Owner @($spn)); $ok = ($now.Count -eq 1 -and $now[0].Sam -eq $ServiceAccount) }
Write-Output ('After: {0} is held by: {1}' -f $spn, ((@(Find-Owner @($spn)) | ForEach-Object { $_.Sam }) -join ', '))
if (-not $ok) { Exit-Result 2 ('Result: stopped partway - the global catalog does not show exactly one owner yet: wait for replication and run the script again. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} belongs to {1} only. Clients pick up the change with their next ticket (klist purge on a test client to see it at once).' -f $spn, $ServiceAccount)
```

### RP-30: Let the enrollment web service act for clients at its CA (constrained delegation) (`Fix-EnrollmentWebDelegation.ps1`)
- Offered by the product: no, under revision: Repaired in FIX-6 for AUDIT-6B A6B-15 (the risk names protocol transition as High; an undo command is printed; the backup is kept under ProgramData) and re-proven in the lab in FIX-6 (it also refuses a host that is not a CA host). Not offerable while its cause cannot be confirmed (docs/ROADMAP.md, engine gaps: the run infers the account from the SPN, it cannot read which account runs the pools). Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `ces-delegation-missing`; class Repair
- Applies to:        topic `CES_DELEGATION_MISSING`.
- Where to run:      On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Afterwards run RP-28 with -PurgeKerberosTickets on the CES server.
- Rights needed:     Domain administrator (setting delegation needs the right to enable accounts to be trusted for delegation).
- Why it happens:    The delegation was never set, was removed by a review of delegation rights, or still names an old CA host.
- Why the fix works: CES passes each request to the CA as the client; Kerberos constrained delegation to the CA host's HOST and rpcss services lets it do that (Microsoft's CES guide). "Use any authentication protocol" (-AnyProtocol) is needed for client-certificate or user-name endpoints.
- Safety:            It adds only the four entries HOST/rpcss of the CA host (short and full name), keeps every other entry, refuses an account trusted for unconstrained delegation and exports the old values first. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-ServiceAccount` (required): The sAMAccountName of the account that runs the CES application pool, from the finding. · `-CAHostName` (required): The DNS name of the CA host that the CES fronts, from the finding. · `-AnyProtocol` (optional): Switch: set "use any authentication protocol" (protocol transition), needed for client-certificate or user-name endpoints. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-30-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the export of the old values (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when the four entries (and, with -AnyProtocol, protocol transition) are set; a second run says "Result: nothing to do". Then run RP-28 -PurgeKerberosTickets on the CES server and enrol a test certificate through the CES; the health check's delegation Warning is gone.
- How to undo:       Run the line the script printed after "Undo:": it writes back the delegation list and userAccountControl as they were.
- Risk:              High: with -AnyProtocol (protocol transition) whoever controls the service account can get a ticket to the CA host as any user, without that user's sign-in; without the switch it lets the account act for users who signed in with Kerberos. Treat the account and the CES server like the CA (LAB-BUILD section 9.2).
- Restart impact:    None: nothing restarts; the pool identity keeps Kerberos tickets issued before the change for up to 10 hours unless they are purged (RP-28 -PurgeKerberosTickets, about 9 seconds in the lab).
- Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the delegation list and protocol transition cleared; the printed undo line run, the fault back and detected again, then the script again; a second run said nothing to do; refused: an account that does not exist and a host that no Enrollment Services object names (nothing changed); not offered by the product (cause not confirmable), so the catalog text was run)
- Earlier sessions:
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Warning `NOT_CONFIGURED`, topic `CES_DELEGATION_MISSING` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (the delegation cleared again (the same action as the inject), then this script and RP-28 -PurgeKerberosTickets; a Kerberos enrolment failed before and was issued after)

```powershell
<#
Fix: the account that runs a certificate enrollment web service (CES) may not act for clients at the CA it fronts (no constrained
delegation to HOST and rpcss of the CA host), so every new enrolment through the CES fails at the CA (fix script RP-30).
Run on a domain-joined management computer in Windows PowerShell 5.1, as a domain administrator (setting delegation needs the
"Enable computer and user accounts to be trusted for delegation" right, which domain administrators have).
Example: .\Fix-EnrollmentWebDelegation.ps1 -ServiceAccount svc-cepces -CAHostName sub-ca02.corp.example.test -AnyProtocol

Why the fault happens: the delegation was never set, removed by a review of delegation rights, or still names an old CA host.
Why the fix works: CES passes each request to the CA as the client; Kerberos constrained delegation to the CA host's HOST and rpcss services
is what lets it do that (Microsoft's CES guide). "Use any authentication protocol" (-AnyProtocol) is needed when a client-certificate (or
user-name) endpoint is published; "Kerberos only" is enough for Windows sign-in only.
Safety: the script adds only the four entries HOST/<CA host>, HOST/<short name>, rpcss/<CA host>, rpcss/<short name> and keeps every other
entry; it refuses for an account trusted for unconstrained delegation (a decision, not a repair) and exports the old values first.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it writes back the delegation list and userAccountControl as they were.
#>
[CmdletBinding()]
param(
    # The sAMAccountName of the account that runs the CES application pool (the owner of HTTP/<CES host>).
    [Parameter(Mandatory = $true)][string]$ServiceAccount,
    # The DNS name of the CA host that the CES fronts.
    [Parameter(Mandatory = $true)][string]$CAHostName,
    # Set "use any authentication protocol" (protocol transition): needed for client-certificate or user-name endpoints.
    [switch]$AnyProtocol,
    # Folder for the export of the old values (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-30-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$s = New-Object DirectoryServices.DirectorySearcher(('(sAMAccountName={0})' -f ([string]$ServiceAccount).Replace('\', '\5c').Replace('*', '\2a').Replace('(', '\28').Replace(')', '\29').Replace([string][char]0, '\00')))
$r = $s.FindOne(); if ($null -eq $r) { Exit-Result 1 ('Result: not fixed - no account {0} in this domain. Nothing was changed.' -f $ServiceAccount) }
$e = $r.GetDirectoryEntry()
$fq = $CAHostName.ToLowerInvariant(); $short = ($fq -split '\.')[0].ToUpperInvariant()
try { [void][Net.Dns]::GetHostEntry($fq) } catch { Exit-Result 1 ('Result: not fixed - {0} does not resolve: give the DNS name of the CA host. Nothing was changed.' -f $CAHostName) }
# The CA host must be one AD names for an Enterprise CA (its Enrollment Services object), never any computer.
$cfgNc = [string]([adsi]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$esS = New-Object DirectoryServices.DirectorySearcher([adsi]('LDAP://CN=Enrollment Services,CN=Public Key Services,CN=Services,' + $cfgNc), ('(dNSHostName={0})' -f ([string]$fq).Replace('\', '\5c').Replace('*', '\2a').Replace('(', '\28').Replace(')', '\29').Replace([string][char]0, '\00')))
if ($null -eq $esS.FindOne()) { Exit-Result 1 ('Result: not fixed - {0} is not the host of an Enterprise CA of this forest (no Enrollment Services object names it): give the CA host. Nothing was changed.' -f $CAHostName) }
$want = @(('HOST/{0}' -f $short), ('HOST/{0}' -f $fq), ('rpcss/{0}' -f $short), ('rpcss/{0}' -f $fq))
# 1. Precheck (read-only).
$uac = [int]$e.Properties['userAccountControl'].Value
$have = @($e.Properties['msDS-AllowedToDelegateTo'] | ForEach-Object { [string]$_ })
Write-Output ('Before: {0} delegates to: {1}; any protocol: {2}' -f $ServiceAccount, $(if ($have.Count) { $have -join ', ' } else { 'nothing' }), (($uac -band 0x1000000) -ne 0))
if (($uac -band 0x80000) -ne 0) { Exit-Result 1 'Result: not fixed - the account is trusted for unconstrained delegation: changing the kind of delegation is a decision (see the guided steps), not this repair. Nothing was changed.' }
$missing = @($want | Where-Object { $w = $_; @($have | Where-Object { $_ -ieq $w }).Count -eq 0 })
$needT = $AnyProtocol -and (($uac -band 0x1000000) -eq 0)
if ($missing.Count -eq 0 -and -not $needT) { Exit-Result 0 'Result: nothing to do - the delegation to HOST and rpcss of the CA host is set.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
@(('userAccountControl={0}' -f $uac)) + @($have | ForEach-Object { 'msDS-AllowedToDelegateTo=' + $_ }) | Out-File (Join-Path $BackupPath ('delegation-{0}.txt' -f $ServiceAccount))
Write-Output ('Backup: {0}' -f (Join-Path $BackupPath ('delegation-{0}.txt' -f $ServiceAccount)))
$dn = ([string]$e.Properties['distinguishedName'][0]) -replace "'", "''"
$undo = "Undo: `$a = [adsi]'LDAP://{0}'; `$a.Properties['msDS-AllowedToDelegateTo'].Clear(); {1}`$a.Properties['userAccountControl'].Value = {2}; `$a.CommitChanges()" -f $dn, (($have | ForEach-Object { "[void]`$a.Properties['msDS-AllowedToDelegateTo'].Add('{0}'); " -f $_ }) -join ''), $uac
# 3. Change.
$changed = $true
foreach ($m in $missing) { [void]$e.Properties['msDS-AllowedToDelegateTo'].Add($m) }
if ($needT) { $e.Properties['userAccountControl'].Value = ($uac -bor 0x1000000) }
$e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('msDS-AllowedToDelegateTo', 'userAccountControl'))
$now = @($e.Properties['msDS-AllowedToDelegateTo'] | ForEach-Object { [string]$_ })
$uac2 = [int]$e.Properties['userAccountControl'].Value
Write-Output ('After: {0} delegates to: {1}; any protocol: {2}' -f $ServiceAccount, ($now -join ', '), (($uac2 -band 0x1000000) -ne 0))
if (@($want | Where-Object { $w = $_; @($now | Where-Object { $_ -ieq $w }).Count -eq 0 }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - the entries are not all there. The state before the change is in {0}.' -f $BackupPath) }
if ($AnyProtocol -and (($uac2 -band 0x1000000) -eq 0)) { Exit-Result 2 ('Result: stopped partway - "use any authentication protocol" is not set. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the account may act for clients at the CA. On the CES server run Fix-EnrollmentWebPools.ps1 -PurgeKerberosTickets (the pool identity keeps tickets issued before this change for up to 10 hours), then test an enrolment.'
```

### RP-31: Enable or unlock the account of the enrollment web services (`Enable-EnrollmentWebServiceAccount.ps1`)
- Offered by the product: no, under revision: Repaired in FIX-6 for AUDIT-6B A6B-15 (the risk is Medium: the account may have been disabled on purpose; an undo command is printed; the backup is kept under ProgramData) and re-proven in the lab in FIX-6. Not offerable while its cause cannot be confirmed (docs/ROADMAP.md, engine gaps: the run infers the account from the SPN, it cannot read which account runs the pools). Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `ces-account-disabled`; class Repair
- Applies to:        topic `CES_ACCOUNT_DISABLED`.
- Where to run:      On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Afterwards run RP-28 on the CES server.
- Rights needed:     Domain administrator (or an account allowed to enable and unlock that account).
- Why it happens:    The account was disabled on purpose or by a clean-up of accounts that "never sign in", or it was locked out by repeated attempts with an old password (often a pool whose stored password is out of step).
- Why the fix works: An enabled, unlocked account can sign in again, so IIS can start the pools under it and domain controllers issue Kerberos tickets for its service names again.
- Safety:            It only clears the "disabled" flag and the lockout of this one account, refuses an account that holds no HTTP/ service name, records the old state first and does not change the password. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-ServiceAccount` (required): The sAMAccountName of the account that runs the CES and CEP application pools, from the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-31-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when the account is enabled and not locked out; a second run says "Result: nothing to do". Then RP-28 on the CES server starts the pools, and the health check's account Fail and HTTP 503 Fails are gone.
- How to undo:       Run the line the script printed after "Undo:": it writes back userAccountControl as it was (disabled again). A cleared lockout is not put back.
- Risk:              Medium: it re-enables an account that may have been disabled on purpose (a retired or a compromised service account): ask its owner first. It does not change the password.
- Restart impact:    None: nothing restarts; the pools start afterwards with RP-28 (about 9 seconds in the lab).
- Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the account disabled; the printed undo line run, the fault back and detected again, then the script again; a second run said nothing to do; refused an account that holds no HTTP/ name (nothing changed); not offered by the product (cause not confirmable), so the catalog text was run)
- Earlier sessions:
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Fail `SERVICE_FAILING`, topic `CES_ACCOUNT_DISABLED` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (the account disabled again and IIS restarted (the same action as the inject), then this script and RP-28 again)

```powershell
<#
Fix: the account that runs the certificate enrollment web services (CES/CEP) is disabled or locked out, so their application pools
cannot start and the addresses answer HTTP 503 (fix script RP-31).
Run on a domain-joined management computer in Windows PowerShell 5.1, as a domain administrator (or an account allowed to enable and
unlock that account). Afterwards run the pool repair on the CES/CEP server (Fix-EnrollmentWebPools.ps1, fix script RP-28).
Example: .\Enable-EnrollmentWebServiceAccount.ps1 -ServiceAccount svc-cepces

Why the fault happens: the account was disabled on purpose or by a clean-up of accounts that "never sign in" (a service account signs in
only as an application pool), or it was locked out by repeated attempts with an old password (very often a pool whose stored password
is out of step after a password change: fix the stored password with RP-28 -PoolCredential first, or it locks out again).
Why the fix works: an enabled, unlocked account can sign in again, so IIS can start the pools under it and domain controllers issue
Kerberos tickets for its service names again.
Safety: the script only clears the "disabled" flag and the lockout of this one account, refuses an account that does not hold an HTTP/
service name (so it is not used on an arbitrary account by mistake) and records the old state first. It does not change the password.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it writes back userAccountControl as it was. A cleared lockout is not put back.
#>
[CmdletBinding()]
param(
    # The sAMAccountName of the account that runs the CES and CEP application pools.
    [Parameter(Mandatory = $true)][string]$ServiceAccount,
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-31-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# The name goes into an LDAP filter: escaped as RFC 4515 says, so a name with * ( ) or \ cannot widen the search.
$q = ([string]$ServiceAccount).Replace('\', '\5c').Replace('*', '\2a').Replace('(', '\28').Replace(')', '\29').Replace([string][char]0, '\00')
$s = New-Object DirectoryServices.DirectorySearcher(('(sAMAccountName={0})' -f $q))
$r = $s.FindOne(); if ($null -eq $r) { Exit-Result 1 ('Result: not fixed - no account {0} in this domain. Nothing was changed.' -f $ServiceAccount) }
$e = $r.GetDirectoryEntry()
# 1. Precheck (read-only).
$e.RefreshCache(@('msDS-User-Account-Control-Computed', 'lockoutTime'))
$uac = [int]$e.Properties['userAccountControl'].Value
$locked = (([int]$e.Properties['msDS-User-Account-Control-Computed'].Value -band 0x10) -ne 0)
$disabled = (($uac -band 2) -ne 0)
$http = @($e.Properties['servicePrincipalName'] | Where-Object { [string]$_ -like 'HTTP/*' })
Write-Output ('Before: {0} disabled={1} lockedOut={2}; HTTP names: {3}' -f $ServiceAccount, $disabled, $locked, $(if ($http.Count) { $http -join ', ' } else { 'none' }))
if ($http.Count -eq 0) { Exit-Result 1 ('Result: not fixed - {0} holds no HTTP/ service name, so it is not the account of an enrollment web service: check the name. Nothing was changed.' -f $ServiceAccount) }
if (-not $disabled -and -not $locked) { Exit-Result 0 'Result: nothing to do - the account is enabled and not locked out (if the pools still fail, run Fix-EnrollmentWebPools.ps1 on the server).' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
('userAccountControl={0}; lockedOut={1}' -f $uac, $locked) | Out-File (Join-Path $BackupPath ('account-{0}.txt' -f $ServiceAccount))
Write-Output ('Backup: {0}' -f (Join-Path $BackupPath ('account-{0}.txt' -f $ServiceAccount)))
$undo = "Undo: `$a = [adsi]'LDAP://{0}'; `$a.Properties['userAccountControl'].Value = {1}; `$a.CommitChanges()" -f (([string]$e.Properties['distinguishedName'][0]) -replace "'", "''"), $uac
# 3. Change.
$changed = $true
if ($disabled) { $e.Properties['userAccountControl'].Value = ($uac -band (-bnot 2)) }
if ($locked) { $e.Properties['lockoutTime'].Value = 0 }
$e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('userAccountControl', 'msDS-User-Account-Control-Computed'))
$d2 = (([int]$e.Properties['userAccountControl'].Value -band 2) -ne 0); $l2 = (([int]$e.Properties['msDS-User-Account-Control-Computed'].Value -band 0x10) -ne 0)
Write-Output ('After: {0} disabled={1} lockedOut={2}' -f $ServiceAccount, $d2, $l2)
if ($d2 -or $l2) { Exit-Result 2 ('Result: stopped partway - the account is still disabled or locked out. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the account can sign in again. Now start the pools on the CES/CEP server (Fix-EnrollmentWebPools.ps1).'
```

### RP-32: Bind a valid TLS certificate for every name to the enrollment web services (`Fix-EnrollmentWebTlsBinding.ps1`)
- Offered by the product: no, under revision: Repaired in FIX-6 for AUDIT-6B A6B-12 (the certificate's names are read as DER and its chain with Test-Certificate, the same in every display language; the key is proven by the binding and a handshake; any failure of the change or the check puts the old binding back; an undo command is printed; the backup is kept under ProgramData). Not offerable while its cause is not confirmed by the run (docs/ROADMAP.md, engine gaps). Re-proven in the lab in FIX-6. Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). FIX-13 (owner decision D56): it backs up only to its D32 folder (nothing in IIS's own backup store), and its printed undo line keeps $_ (before, the line lost it and could not bind the old certificate again); re-proven in the lab in FIX-13. NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `enrollment-web-tls-certificate-wrong`; class Repair
- Applies to:        `TLS_NAME_MISMATCH`, category `CES`; or `TLS_HANDSHAKE_FAIL`, category `CES`.
- Where to run:      On the CES/CEP server named in the finding, in an elevated Windows PowerShell 5.1 window. A valid certificate for the names must already be in the computer's Personal store.
- Rights needed:     Local administrator on the CES/CEP server.
- Why it happens:    The certificate was deleted or renewed and the binding still names the old thumbprint (the server keeps serving it from memory until a restart), or a certificate for another name (often the server's own name only, not the alias in the addresses) was bound.
- Why the fix works: IIS hands every client the certificate the binding names; binding a valid certificate that covers every name clients use, with its private key, lets the handshake and the name check succeed.
- Safety:            It only chooses a certificate that is valid now, allows Server Authentication, chains to a trusted root without a revoked certificate and covers every name given; it refuses when none does, and records the old thumbprint and a copy of the IIS configuration first. The key is proven by the binding and a handshake with every name: when either fails, the old binding is put back at once. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-HostName` (required): Every DNS name clients use for the CES/CEP addresses (the alias from the finding first; add the server's own name, separated by commas). · `-SiteName` (optional; default `'Default Web Site'`): The IIS web site that hosts CES and CEP. · `-Port` (optional; default `443`): The HTTPS port of the site. · `-BindingInformation` (optional; default `''`): Only when the site has several https bindings on that port: the one to repair, as IIS writes it (address:port:host name). · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-32-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the copy of the IIS configuration and the record of the old binding (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only after a handshake with every name gets the new certificate and passes the name and chain checks; a second run says "Result: nothing to do". Then run the health check: the TLS Warnings of the CES addresses (and "closes every TLS handshake") are gone.
- How to undo:       Run the line the script printed after "Undo:": it binds the old certificate again (or removes the binding when there was none). The script itself puts the old binding back when its change or check fails.
- Risk:              Low: it only rebinds HTTPS to a certificate that passes the same checks clients make.
- Restart impact:    None: the new binding is used for the next connection (within 2 seconds in the lab).
- Proven in lab (FIX-13): inject 2026-12-09 · detect 2026-12-09 · fix 2026-12-09 · verify 2026-12-09 · undo 2026-12-09 (a certificate naming only the server (no Server Authentication purpose) bound; refused a name that no certificate covers (exit 1, nothing changed); the printed undo line run as printed (FIX-13 corrected it: it had lost $_ and could not bind the old certificate again), the fault back, then the script again (exit 0); a second run said nothing to do (exit 0); backup only in its folder under %ProgramData% (a copy of applicationHost.config and the old binding) for Administrators and SYSTEM only; nothing new in IIS's own backup store after any run; not offered by the product (cause not confirmable), so the catalog text was run)
- Earlier sessions:
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (a certificate naming only the server (no Server Authentication purpose) bound; the printed undo line run on the CES server, the fault back and detected again (Warning CHAIN_INVALID), then the script again; a second run said nothing to do; refused a name that no certificate covers (nothing changed); not offered by the product (cause not confirmable), so the catalog text was run)
  - Proven in lab (BUILD-3): inject 2026-12-01 · detect 2026-12-02 (Warning `TLS_NAME_MISMATCH`, topic `CES_CEP_ENDPOINT_FAIL` (administrator and normal user); Warning `TLS_HANDSHAKE_FAIL`, topic `CES_CEP_ENDPOINT_FAIL` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (a certificate naming only the server bound again (the inject of D4), then deleted while bound and the server restarted (D3), and the script again)

```powershell
<#
Fix: the HTTPS binding of the certificate enrollment web services (CES/CEP) uses a certificate that no longer exists in the computer's
store, or one that does not name the host name clients use, so the TLS handshake fails or clients reject the name (fix script RP-32).
Run ON THE CES/CEP SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. A valid certificate for the names must
already be in the computer's Personal store (request one from the web server template first if there is none).
Example: .\Fix-EnrollmentWebTlsBinding.ps1 -HostName enroll.corp.example.test,cepces01.corp.example.test

Why the fault happens: the certificate was deleted or renewed and the binding still names the old thumbprint, or a certificate for another
name (often the server's own name only, not the alias in the addresses) was bound.
Why the fix works: IIS hands every client the certificate the binding names; binding a valid certificate that covers every name clients
use (and has its private key) lets the handshake and the name check succeed.
Safety: the script only chooses a certificate that is valid now, has its private key, allows Server Authentication, chains to a trusted
root and covers every name given; it refuses when none does, and records the old thumbprint and a copy of the IIS configuration first.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-32-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the IIS configuration (applicationHost.config) and the old thumbprint; nothing is written to IIS's own backup store.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it binds the old certificate again (or removes the binding when there
was none).
#>
[CmdletBinding()]
param(
    # Every DNS name clients use for the CES/CEP addresses (the alias first), for example enroll.corp.example.test.
    [Parameter(Mandatory = $true)][string[]]$HostName,
    # The IIS web site that hosts CES and CEP.
    [string]$SiteName = 'Default Web Site',
    # The HTTPS port of the site.
    [int]$Port = 443,
    # Only when the site has several https bindings on that port: the one to repair, as IIS writes it (address:port:host name), for example *:443:enroll.corp.example.test.
    [string]$BindingInformation = '',
    # Folder for the copy of the IIS configuration and the record of the old binding (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-32-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
Import-Module WebAdministration
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
$HostName = @($HostName | ForEach-Object { $_ -split ',' } | Where-Object { $_ } | ForEach-Object { $_.Trim().ToLowerInvariant() })
function Test-Covers($Cert, [string]$Name) {
    # The DNS names of the subject alternative name, read from its DER (tag 0x82), never from formatted text (that text depends on the
    # display language).
    $san = $Cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.17' }
    $names = @()
    if ($san) {
        $b = $san.RawData; $p = 2; if ($b[1] -ge 0x80) { $p = 2 + ($b[1] - 0x80) }
        while ($p -lt $b.Length) {
            $tag = $b[$p]; $l = [int]$b[$p + 1]; $h = 2
            if ($l -ge 0x80) { $k = $l - 0x80; $l = 0; for ($i = 0; $i -lt $k; $i++) { $l = ($l * 256) + $b[$p + 2 + $i] }; $h = 2 + $k }
            if ($tag -eq 0x82) { $names += [Text.Encoding]::ASCII.GetString($b, $p + $h, $l).ToLowerInvariant() }
            $p = $p + $h + $l
        }
    }
    foreach ($n in $names) { if ($n -eq $Name -or ($n.StartsWith('*.') -and $Name.EndsWith($n.Substring(1)) -and ($Name.Split('.').Count -eq $n.Split('.').Count))) { return $true } }
    return $false
}
function Get-Handshake([string]$Name) {
    $c = New-Object Net.Sockets.TcpClient
    try {
        $c.Connect($connectTo, $Port)
        $ssl = New-Object Net.Security.SslStream($c.GetStream(), $false)
        try { $ssl.AuthenticateAsClient($Name); return ('OK {0}' -f $ssl.RemoteCertificate.GetCertHashString()) } catch { return ('FAIL {0}' -f $_.Exception.InnerException.Message) } finally { $ssl.Dispose() }
    } catch { return ('FAIL {0}' -f $_.Exception.Message) } finally { $c.Close() }
}
# 1. Precheck (read-only).
# The https binding on the port, and the certificate entry that belongs to it: all addresses (0.0.0.0!port), one address
# (address!port) or a host name with Server Name Indication (!port!host name). Several bindings on the port: name one with -BindingInformation.
$all = @(Get-WebBinding -Name $SiteName -Protocol https | Where-Object { [string]$_.bindingInformation -match (':{0}:' -f $Port) })
if ($BindingInformation) { $all = @($all | Where-Object { [string]$_.bindingInformation -eq $BindingInformation }) }
if ($all.Count -eq 0) { Exit-Result 1 ('Result: not fixed - the site {0} has no https binding on port {1}{2}. Nothing was changed.' -f $SiteName, $Port, $(if ($BindingInformation) { ' that reads ' + $BindingInformation } else { '' })) }
if ($all.Count -gt 1) { Exit-Result 1 ('Result: not fixed - the site {0} has {1} https bindings on port {2} ({3}): give the one to repair with -BindingInformation. Nothing was changed.' -f $SiteName, $all.Count, $Port, (($all | ForEach-Object { [string]$_.bindingInformation }) -join ', ')) }
$binding = $all[0]
$bm = [regex]::Match([string]$binding.bindingInformation, '^(.*):(\d+):(.*)$')
$bindIp = $bm.Groups[1].Value; $bindHost = $bm.Groups[3].Value
$sni = (([int]$binding.sslFlags) -band 1) -ne 0
if ($sni) { $sslPath = 'IIS:\SslBindings\!{0}!{1}' -f $Port, $bindHost } elseif ($bindIp -in @('*', '', '0.0.0.0')) { $sslPath = 'IIS:\SslBindings\0.0.0.0!{0}' -f $Port } else { $sslPath = 'IIS:\SslBindings\{0}!{1}' -f $bindIp, $Port }
# The handshake goes to the address the binding listens on (this computer for an all-addresses binding).
$connectTo = $(if ($bindIp -in @('*', '', '0.0.0.0')) { 'localhost' } else { $bindIp })
$sslEntry = Get-Item $sslPath -ErrorAction SilentlyContinue
$oldHash = $(if ($sslEntry) { [string]$sslEntry.Thumbprint } else { '' })
$oldCert = $(if ($oldHash) { Get-Item ('Cert:\LocalMachine\My\{0}' -f $oldHash) -ErrorAction SilentlyContinue } else { $null })
Write-Output ('Before: binding https {0} ({3}) uses {1} ({2})' -f $binding.bindingInformation, $(if ($oldHash) { $oldHash } else { 'no certificate' }), $(if ($oldCert) { $oldCert.Subject } else { 'NOT in the computer store' }), $(if ($sni) { 'Server Name Indication' } elseif ($connectTo -eq 'localhost') { 'all addresses' } else { 'one address' }))
foreach ($n in $HostName) { Write-Output ('  handshake as {0}: {1}' -f $n, (Get-Handshake $n)) }
$now = Get-Date
function Test-CertUsable($Cert) {
    # The chain: Test-Certificate (in-box PKI module) builds it on this server with the SSL policy and checks revocation; it answers true
    # or false, the same in every display language. The key is proven by the binding itself and the handshake after it: when either
    # fails, the old binding is put back.
    try { return [bool](Test-Certificate -Cert $Cert -Policy SSL -ErrorAction Stop -WarningAction SilentlyContinue) } catch { return $false }
}
$fits = { param($c) $c.NotBefore -le $now -and $c.NotAfter -gt $now.AddDays(1) -and (Test-CertUsable $c) -and
    (@($c.EnhancedKeyUsageList | Where-Object { $_.ObjectId -eq '1.3.6.1.5.5.7.3.1' }).Count -gt 0) -and
    (@($HostName | Where-Object { -not (Test-Covers $c $_) }).Count -eq 0) }
if ($null -ne $oldCert -and (& $fits $oldCert)) { Exit-Result 0 'Result: nothing to do - the bound certificate exists, is valid and covers every name.' }
$pick = Get-ChildItem Cert:\LocalMachine\My | Where-Object { & $fits $_ } | Sort-Object NotAfter -Descending | Select-Object -First 1
if ($null -eq $pick) { Exit-Result 1 ('Result: not fixed - no certificate in the computer''s Personal store is valid, allows Server Authentication, chains to a trusted root without a revoked certificate and covers {0}: request one (web server template) first. Nothing was changed.' -f ($HostName -join ', ')) }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -LiteralPath (Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config') -Destination $BackupPath
('old thumbprint {0}' -f $oldHash) | Out-File (Join-Path $BackupPath 'binding-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'binding-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = $(if ($oldHash) { "Undo: Import-Module WebAdministration; Remove-Item '{3}'; (Get-WebBinding -Name '{1}' -Protocol https | Where-Object {{ `$_.bindingInformation -eq '{4}' }}).AddSslCertificate('{2}', 'My')" -f $Port, $SiteName, $oldHash, $sslPath, $binding.bindingInformation } else { "Undo: Import-Module WebAdministration; Remove-Item '{0}'" -f $sslPath })
# 3. Change: bind the chosen certificate to the https binding. Any failure puts the old binding back at once.
$changed = $true
$rollback = {
    Remove-Item $sslPath -ErrorAction SilentlyContinue
    if ($oldHash) { $binding.AddSslCertificate($oldHash, 'My') }
}
try {
    if ($sslEntry) { Remove-Item $sslPath }
    $binding.AddSslCertificate($pick.Thumbprint, 'My')
}
catch { & $rollback; Exit-Result 2 ('Result: stopped partway - binding the new certificate failed ({0}); the old binding was put back (check it with netsh http show sslcert). The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath) }
Write-Output ('Bound {0} ({1}, until {2:yyyy-MM-dd})' -f $pick.Thumbprint, $pick.Subject, $pick.NotAfter)
Start-Sleep -Seconds 2
# 4. Verify: a handshake with every name gets the new certificate and passes the name and chain checks.
$bad = 0
foreach ($n in $HostName) { $h = Get-Handshake $n; Write-Output ('After: handshake as {0}: {1}' -f $n, $h); if ($h -notlike ('OK {0}' -f $pick.Thumbprint)) { $bad++ } }
if ($bad -gt 0) { & $rollback; Exit-Result 2 ('Result: stopped partway - the handshake does not pass for every name; the old binding was put back (check it with netsh http show sslcert). The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - HTTPS serves a valid certificate for every name clients use.'
```

### RP-33: Remove a stale CES address from the CA's Enrollment Services object (`Remove-StaleEnrollmentServerUrl.ps1`)
- Offered by the product: no, withdrawn: AUDIT-6B A6B-03: withdrawn (owner decision D26). It removes the published address of a service that can be alive when only the computer that runs it cannot resolve or reach the host. Not offerable until rebuilt with a positive proof of retirement and proven again. Rebuilt in FIX-6 (Part B): the script proves in itself, as the health check does (docs/FIX-MODE.md 12.6), that the host is gone (the DNS servers of its own domain and the directory), never from "this computer cannot resolve or reach it"; it writes every value to files and prints an undo command. Rebuilt again in FIX-8 for VERIFY-1 V1-03: for an alias the directory half was always true; the proof now needs that no account of the forest holds HTTP/<host> or HOST/<host> and that a Kerberos address of the host is published. The health check still does not confirm the cause (ces-host-retired), so it is never offered. Stays withdrawn until verified by another session and an owner decision (D26, D33).
- Repairs (cause):  `ces-host-retired`; class Removal
- Applies to:        `DNS_FAIL`, category `CES`, topic `DNS_NO_ANSWER`.
- Where to run:      On a domain-joined management computer, in Windows PowerShell 5.1, as that account.
- Rights needed:     Enterprise Admin (the object is in the Configuration partition).
- Why it happens:    CES setup writes its address into msPKI-Enrollment-Servers of the CA's Enrollment Services object; removing the role, renaming the host or moving the service does not always remove it.
- Why the fix works: Clients and the policy service read the CES addresses from that attribute; without the stale value nobody is sent to the dead host.
- Safety:            It acts only when the host of the address is proven gone: the DNS servers of its own domain have no such name, no account of the forest holds its Kerberos names HTTP/<host> or HOST/<host> (a live CES that signs clients in with Kerberos must hold one, so a CES whose DNS name was only deleted is refused), and a Kerberos address of that host is published; "this computer cannot resolve or reach it" is never enough. It removes only that one address and writes every value to files first.
- Parameters:        `-CAName` (required): The CA's name (the Enrollment Services object's name), from the finding. · `-Url` (required): The stale CES address exactly as the finding shows it. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-33-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the export of the old values (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when the value is gone; a second run says "Result: nothing to do". Then run the health check: the DNS Fail of that CES address is gone.
- How to undo:       Run the line the script printed after "Undo:": it adds the address again exactly as it was.
- Risk:              High: it removes an address clients use to enrol. It acts only when the host of the address is proven gone; a service whose name only this computer cannot resolve is refused.
- Restart impact:    None: clients read the list at their next policy refresh.
- Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (on a test address of a nonexistent host (ghost CA): the printed undo line put the address back exactly, then the script again; a second run said nothing to do; refused the live CES address (its DNS name and its HTTP/ name on the service account) and a nonexistent host with no Kerberos address; never offered by the product (cause not confirmable))
- Earlier sessions:
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (on a test address of a nonexistent host: the printed undo line put the address back exactly, then the script again; a second run said nothing to do; refused the live CES address, also while this computer could not resolve the CA; not offered by the product (cause not confirmable: the CES analyzer makes no proof of retirement))
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Fail `DNS_FAIL`, topic `DNS_NO_ANSWER` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (the stale value added again (the same action as the inject), then the script again; it refused the live address)

```powershell
<#
Fix: an Enterprise CA still publishes the address of an enrollment web service (CES) whose host no longer exists (fix script RP-33).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the value is in the Configuration partition).
Example: .\Remove-StaleEnrollmentServerUrl.ps1 -CAName Example-Sub-CA -Url https://old-enroll.corp.example.test/Example-Sub-CA_CES_Kerberos/service.svc/CES

Why the fault happens: removing a CES server without removing its address from the CA's Enrollment Services object leaves the address
published; clients try it first and wait for it to fail.
Why the fix works: clients read the list of addresses from the object; without the dead one they go to a working one at once.
Safety: it acts only when the host of the address is proven gone: the DNS servers of its own domain have no such name, no account of the
forest holds its Kerberos names HTTP/<host> or HOST/<host> (a live CES that signs clients in with Kerberos must hold one), and a
Kerberos address of that host is published; "this computer cannot resolve or reach it" is never enough. It removes only that one
address and writes every value to files first.
Undo: the script prints the exact command at the end ("Undo: ..."): it adds the address again exactly as it was.
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # The address of the retired service exactly as the finding shows it.
    [Parameter(Mandatory = $true)][string]$Url,
    # Folder for the export of the old values (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-33-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
# Proof of retirement, never "this computer cannot resolve or reach it". 1. The DNS servers of the host's own domain (its domain
# controllers, at most three), asked directly, each one that answers says the name does not exist (DNS error 9003, the same in every
# display language), and at least one answers. 2. No account of the forest (global catalog) holds HTTP/<host> or HOST/<host> and no
# computer has that DNS name, and the same search finds a domain controller's own HOST/ name. 3. A Kerberos address of the host is
# published, so a live service behind it would hold that name.
function Get-RetirementProof([string]$HostName, [bool]$KerberosPublished) {
    $lines = New-Object System.Collections.ArrayList
    $h = ([string]$HostName).Trim().TrimEnd('.').ToLowerInvariant()
    $no = { param($why) [void]$lines.Add($why); return [pscustomobject]@{ Proven = $false; Lines = @($lines) } }
    if ($h -notmatch '^[a-z0-9-]+(\.[a-z0-9-]+)+$') { return (& $no ('"{0}" is not a DNS host name' -f $HostName)) }
    $dom = $h.Substring($h.IndexOf('.') + 1)
    $forest = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest()
    $d = @($forest.Domains | Where-Object { $_.Name -ieq $dom })
    if ($d.Count -eq 0) { return (& $no ('{0} is not a domain of this forest, so its DNS servers are not known' -f $dom)) }
    # A domain whose controllers cannot be listed, or that lists none, proves nothing (and must not stop the script with an error).
    $dcs = @()
    try { $dcs = @($d[0].DomainControllers | Select-Object -First 3 | ForEach-Object { [string]$_.Name } | Where-Object { $_ }) } catch { return (& $no ('the domain controllers of {0} could not be listed ({1})' -f $dom, $_.Exception.Message)) }
    if ($dcs.Count -eq 0) { return (& $no ('the domain {0} lists no domain controller, so its DNS servers cannot be asked' -f $dom)) }
    $nx = 0; $exists = 0
    foreach ($dc in $dcs) {
        try {
            $r = @(Resolve-DnsName -Name $h -Type A -Server $dc -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop)
            $exists++; [void]$lines.Add(('DNS server {0}: the name exists' -f $dc))
        }
        catch {
            if ($_.Exception.NativeErrorCode -eq 9003) { $nx++; [void]$lines.Add(('DNS server {0}: no such name' -f $dc)) }
            else { [void]$lines.Add(('DNS server {0}: no usable answer ({1})' -f $dc, $_.Exception.Message)) }
        }
    }
    # The host of a CES address is normally an alias, which never has a computer account, so "no computer account" proves
    # nothing for it. What a live service cannot lack is its Kerberos name: a CES that signs clients in with Kerberos needs HTTP/<host> (or
    # HOST/<host> on a computer of that name) on the account it runs as. So: no account of the forest (any kind) holds either name and no
    # computer has that DNS name; the same search finds a domain controller's own HOST/ name (an account that cannot see service names
    # proves nothing by finding none); and a Kerberos address of the host is published (without one the directory cannot tell).
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(|(servicePrincipalName=HTTP/{0})(servicePrincipalName=HOST/{0})(dNSHostName={0}))' -f $h))
    [void]$s.PropertiesToLoad.Add('sAMAccountName')
    $holders = @($s.FindAll() | ForEach-Object { [string]$_.Properties['samaccountname'][0] })
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(servicePrincipalName=HOST/{0})' -f $dcs[0]))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} account(s) hold HTTP/{1} or HOST/{1} or are named {1}{2}; a domain controller''s own HOST/ name {3}' -f $holders.Count, $h, $(if ($holders.Count) { ' (' + ($holders -join ', ') + ')' } else { '' }), $(if ($seen -gt 0) { 'found (the search sees service names)' } else { 'NOT found (the search proves nothing)' })))
    [void]$lines.Add($(if ($KerberosPublished) { ('Published: a Kerberos address of {0} (a live service behind it must hold HTTP/{0})' -f $h) } else { ('Published: no Kerberos address of {0}, so the directory cannot show whether a service still answers for that name' -f $h) }))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $holders.Count -eq 0 -and $seen -gt 0 -and $KerberosPublished)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
$dn = 'CN={0},CN=Enrollment Services,{1}' -f $CAName, $pks
if (-not [ADSI]::Exists('LDAP://' + $dn)) { Write-Output ('Result: nothing to do - no Enrollment Services object {0}, so it publishes no address.' -f $CAName); return }
$e = [ADSI]('LDAP://' + $dn)
# 1. Precheck (read-only).
$vals = @($e.Properties['msPKI-Enrollment-Servers'] | ForEach-Object { [string]$_ })
$match = @($vals | Where-Object { (($_ -split "`n") | Where-Object { $_ -like 'http*' } | Select-Object -First 1).Trim() -ieq $Url.Trim() })
Write-Output ('Before: {0} publishes {1} CES address(es); matching {2}' -f $CAName, $vals.Count, $match.Count)
if ($match.Count -eq 0) { Write-Output 'Result: nothing to do - the address is not published (any more).'; return }
$u = [Uri]$Url
# A Kerberos address of the same host (authentication type 2, the second line of the value) makes the directory half of the proof real.
$kerberos = @($vals | Where-Object { $kParts = @(([string]$_ -split "`n") | ForEach-Object { $_.Trim() }); $kUrl = @($kParts | Where-Object { $_ -like 'http*' } | Select-Object -First 1); $kParts.Count -ge 2 -and $kParts[1] -eq '2' -and $kUrl.Count -eq 1 -and ([Uri]$kUrl[0]).Host -ieq $u.Host }).Count -gt 0
$proof = Get-RetirementProof $u.Host $kerberos
foreach ($l in $proof.Lines) { Write-Output ('Proof: ' + $l) }
if (-not $proof.Proven) { throw ('Result: not fixed - it is not proven that the host {0} is gone (see the lines "Proof:" above): a service whose host only this computer cannot resolve or reach is not retired; repair the name (DNS) or the service instead. Nothing was changed.' -f $u.Host) }
# 2. Backup: every value, and each value to remove exactly as it is, as files.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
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
$vals | ForEach-Object { $_ -replace "`n", ' | ' } | Out-File (Join-Path $BackupPath ('msPKI-Enrollment-Servers-{0}.txt' -f $CAName))
$set = New-Object System.Collections.ArrayList; $i = 0
foreach ($m in $match) { $i++; $f = Join-Path $BackupPath ('removed-{0}.txt' -f $i); [IO.File]::WriteAllText($f, $m); if (-not (Test-Path -LiteralPath $f)) { throw 'Result: not fixed - the backup could not be written. Nothing was changed.' }; [void]$set.Add(("[void]`$e.Properties['msPKI-Enrollment-Servers'].Add([IO.File]::ReadAllText('{0}'))" -f ($f -replace "'", "''"))) }
Write-Output ('Backup: {0}' -f $BackupPath)
$undo = "Undo: `$e = [adsi]'LDAP://{0}'; {1}; `$e.CommitChanges()" -f ($dn -replace "'", "''"), ($set -join '; ')
# 3. Change.
foreach ($m in $match) { [void]$e.Properties['msPKI-Enrollment-Servers'].Remove($m) }
$e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('msPKI-Enrollment-Servers'))
$left = @($e.Properties['msPKI-Enrollment-Servers'] | Where-Object { ([string]$_) -match [regex]::Escape($Url.Trim()) })
Write-Output ('After: {0} publishes {1} CES address(es)' -f $CAName, @($e.Properties['msPKI-Enrollment-Servers']).Count)
if ($left.Count -gt 0) { Write-Output $undo; throw 'Result: not fixed - the value is still there.' }
Write-Output 'Result: fixed - the address of the retired service is no longer published.'
Write-Output $undo
```

### RP-34: HTTPS with Extended Protection on the enrollment web services (relay protection) (`Fix-EnrollmentWebEpa.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`enrollment-web-windows-signin-http`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `enrollment-web-windows-signin-http`; class Repair
- Applies to:        `CONFIG_RISK`, category `CES`, topic `ESC8`; or `CONFIG_RISK`, category `CEP`, topic `ESC8`.
- Where to run:      On the CES/CEP server named in the finding (the name may be a DNS alias of that server), in an elevated Windows PowerShell 5.1 window. A working HTTPS binding must exist.
- Rights needed:     Local administrator on the CES/CEP server.
- Why it happens:    "Require SSL" was cleared or Extended Protection was set to Off or Accept on the Windows sign-in application (often while troubleshooting a client), and the site also listens on HTTP.
- Why the fix works: Microsoft's KB5005413: with "Require SSL" IIS answers HTTP with 403 before any sign-in, and Extended Protection "Required" in IIS with policyEnforcement="Always" in the service's web.config binds the Windows sign-in to the TLS channel, which a relayed sign-in cannot match. Removing the HTTP binding as well (-RemoveHttpBinding) leaves nothing on HTTP, which only a site that serves nothing else can afford.
- Safety:            The script changes only the CES and CEP applications with Windows sign-in (*_Kerberos) of the site named, keeps every HTTP binding unless -RemoveHttpBinding is given, and refuses that switch when the site serves other applications, virtual directories or files (a CRL folder, OCSP or NDES on HTTP would stop). It refuses in a window that is not elevated and when HTTPS does not answer here, changes nothing when all is right already, and copies the IIS configuration and every web.config into its backup folder first. The HTTP firewall rule is found by its name and turned off only when no site on the server keeps an HTTP binding. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway. Security tools: it changes IIS settings and web.config files on a PKI server; that is expected.
- Parameters:        `-HostName` (optional; default `([Net.Dns]::GetHostEntry([string]$env:COMPUTERNAME).HostName)`): The name in the CES/CEP addresses that the TLS certificate covers (used for the local checks), from the finding. · `-SiteName` (optional; default `'Default Web Site'`): The IIS web site that hosts CES and CEP. · `-RemoveHttpBinding` (optional): Switch: also remove the HTTP bindings of the site (refused when the site serves anything besides CES and CEP). · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-34-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for copies of the IIS configuration, the web.config files and the state before the change. Under ProgramData, not TEMP: the undo needs these copies. Delete it when the undo is no longer needed (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups). · `-TimeoutSeconds` (optional; default `15`): Time limit in seconds for each local test request.
- How to verify:     The script ends with "Result: fixed" only after it has read the settings back on every Windows sign-in application (Require SSL, Extended Protection Required, web.config Always) and HTTP offers no Windows sign-in there while HTTPS answers; a second run says "Result: nothing to do". Then run the health check: the Warning "served over HTTP, not HTTPS, as well ... offers Windows sign-in" is gone.
- How to undo:       Run the line the script printed after "Undo:". It sets Require SSL and Extended Protection back to the old values, copies the saved web.config files back, and (after -RemoveHttpBinding) adds the HTTP bindings back and turns the firewall rule on again if the script turned it off.
- Risk:              Medium: clients that reach CES or CEP over plain HTTP, or that cannot send Extended Protection (channel binding), can no longer sign in there. With -RemoveHttpBinding everything else on that site stops answering over HTTP (CRL and CA certificate downloads, OCSP, NDES), so the script refuses it when the site serves anything besides CES and CEP.
- Restart impact:    Restarts the CES and CEP applications it changes: about 1 second (a settings or web.config change makes IIS start that application again; an application already right is not touched); a request in that second fails and the client retries.
- Proven in lab (LAB-7): inject 2026-12-23 · detect 2026-12-23 (both accounts, Warning ESC8, Confirmed with the cause) · fix 2026-12-23 · verify 2026-12-23 · undo 2026-12-23 (with -RemoveHttpBinding; the fault was an HTTP binding *:80: and an IPv6 one with a host name, the web firewall rule on, and Require SSL and Extended Protection off on the Kerberos enrollment service; from a window that is not elevated (a standard account, on another IIS server) it refused with exit code 1 before it read anything; fixed (exit 0: SSL, Extended Protection, both bindings gone, firewall rule off, the IIS configuration hash-equal to the state before the fault); a second run said nothing to do (exit 0); the printed undo line gave the whole fault back hash-equal; fixed again (exit 0); final runs of both accounts equal to the baseline)
- Earlier sessions:
  - Proven in lab (FIX-4B): inject 2026-12-14 · detect 2026-12-09 (FIX-13: Warning `CONFIG_RISK`, topic `ESC8`, Confirmed with the cause, both accounts; not visible in this cycle, see below) · fix 2026-12-14 · verify 2026-12-14 · undo 2026-12-14 (the Windows sign-in application of the CES without Require SSL and Extended Protection; refused with exit code 1 and nothing changed on a server without CES or CEP and for a name that HTTPS does not answer for; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo line run (the injected state exactly), then the script again (exit 0); the IIS configuration and the web.config hash-equal to those before the fault; final runs of both accounts equal to the baseline; backup folder under %ProgramData% for Administrators and SYSTEM only. The site has no HTTP binding and none was added (outside the authorisation), so the health check could not see the fault in this cycle: its detection is the one of FIX-13, and -RemoveHttpBinding was not run live)
  - Proven in lab (FIX-13): inject 2026-12-09 · detect 2026-12-09 (Warning `CONFIG_RISK`, topic `ESC8`, Confirmed with the cause (administrator and normal user; the FIX-12 build the same)) · fix 2026-12-09 · verify 2026-12-09 · undo 2026-12-09 (the printed undo line run (appcmd sslFlags and EPA back, web.config copied back from the backup folder; the injected state exactly), then the script again (exit 0); a second run said nothing to do (exit 0); backup only in its folder under %ProgramData% (a copy of applicationHost.config, each web.config it changes and the old values) for Administrators and SYSTEM only; nothing new in IIS's own backup store after any run)
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run (appcmd sslFlags and EPA back, web.config copied back), the fault back, then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; -RemoveHttpBinding proven on the CES/CEP server and refused on a CA host whose site also serves CertEnroll, OCSP and NDES; refused: a host without IIS, a second run)
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Warning `CONFIG_RISK`, topic `ESC8` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (Extended Protection, Require SSL and the HTTP binding undone again (the same action as the inject), then the script again)

```powershell
<#
Fix: a certificate enrollment web service (CES/CEP) with Windows sign-in accepts that sign-in over plain HTTP (no "Require SSL", no
Extended Protection), so a captured Windows sign-in can be relayed to it and used to enrol a certificate as the victim (the ESC8
pattern, KB5005413) (fix script RP-34).
Run ON THE CES/CEP SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. A working HTTPS binding must exist.
Example: .\Fix-EnrollmentWebEpa.ps1 -HostName enroll.corp.example.test

Why the fault happens: "Require SSL" was cleared or Extended Protection was set to Off or Accept on the Windows sign-in application (often
while troubleshooting a client), and the site also listens on HTTP.
Why the fix works: with "Require SSL" IIS answers HTTP with 403 before any sign-in, and Extended Protection "Required" in IIS with
policyEnforcement="Always" in the service's web.config binds the sign-in to the TLS channel, which a relayed sign-in cannot match
(KB5005413). -RemoveHttpBinding also removes HTTP from the site, which only a site that serves nothing else can afford.
Safety: only the CES and CEP applications with Windows sign-in (*_Kerberos) of the site named; HTTP bindings stay unless
-RemoveHttpBinding is given, and that switch is refused when the site serves other applications, virtual directories or files (a CRL
folder, OCSP or NDES on HTTP would stop). Refused when HTTPS does not answer here; nothing changes when all is right already. The HTTP
firewall rule is found by its name and turned off only when no site on this server keeps an HTTP binding.
Security tools: the script changes IIS settings and web.config files on a PKI server; that is expected.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-34-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the IIS configuration (applicationHost.config), of every web.config it changes and the old values (the undo needs them);
nothing is written to IIS's own backup store.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed holds
the state before the change, and the printed undo line puts it back).
Undo: the script prints the exact command at the end ("Undo: ...").
#>
[CmdletBinding()]
param(
    # The name in the CES/CEP addresses that the TLS certificate covers (used for the local checks), from the finding.
    [string]$HostName = ([Net.Dns]::GetHostEntry([string]$env:COMPUTERNAME).HostName),
    # The IIS web site that hosts CES and CEP.
    [string]$SiteName = 'Default Web Site',
    # Also remove the HTTP bindings of the site (refused when the site serves anything besides CES and CEP).
    [switch]$RemoveHttpBinding,
    # Folder for copies of the web.config files and the state before the change (created when needed). Under ProgramData, not TEMP: the undo needs these copies.
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-34-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each local test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# IIS answers only an elevated window: without that nothing can be read, and "not there" would be a guess.
function Test-Elevated { (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
if (-not (Test-Elevated)) { Exit-Result 1 'Result: not fixed - this window is not elevated, so the settings of IIS cannot be read or changed. Open Windows PowerShell with "Run as administrator" and run the script again. Nothing was changed.' }
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $appcmd)) { Exit-Result 1 'Result: not fixed - IIS (appcmd.exe) is not on this computer: run the script on the CES/CEP server named in the finding. Nothing was changed.' }
Import-Module WebAdministration
$win = 'system.webServer/security/authentication/windowsAuthentication'
$fwName = 'IIS-WebServerRole-HTTP-In-TCP'
function Get-Answer([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $o = @{ Code = [int]$resp.StatusCode; Auth = [string]$resp.Headers['WWW-Authenticate'] }; $resp.Close(); return $o }
    catch [Net.WebException] { if ($_.Exception.Response) { $x = $_.Exception.Response; return @{ Code = [int]$x.StatusCode; Auth = [string]$x.Headers['WWW-Authenticate'] } } return @{ Code = -1; Auth = '' } }
}
function Get-Ssl([string]$loc) { $v = [string](& $appcmd list config $loc /section:system.webServer/security/access /text:sslFlags); if (-not $v.Trim()) { return 'None' }; return $v.Trim() }
function Get-Epa([string]$loc) { [string](Get-WebConfigurationProperty -PSPath IIS:\ -Location $loc -Filter $win -Name extendedProtection.tokenChecking) }
function Get-Pe([string]$path) { $x = [xml](Get-Content (Join-Path $path 'web.config') -Raw); @($x.SelectNodes('//extendedProtectionPolicy') | ForEach-Object { $_.policyEnforcement }) }
function Get-Literal([string]$s) { "'" + $s.Replace("'", "''") + "'" }
# 1. Precheck (read-only): the Windows sign-in applications; with -RemoveHttpBinding, nothing else on the site; what is not right; HTTPS answers.
if ($null -eq (Get-Website -Name $SiteName)) { Exit-Result 1 ('Result: not fixed - there is no web site {0} on this server. Nothing was changed.' -f $SiteName) }
$all = @(Get-WebApplication -Site $SiteName)
$apps = @($all | Where-Object { $_.path -match '_(CES|CEP)_Kerberos$' })
if ($apps.Count -eq 0) { Exit-Result 1 ('Result: not fixed - no CES or CEP application with Windows sign-in (*_Kerberos) on site {0}: run the script on the server named in the finding. Nothing was changed.' -f $SiteName) }
$http = @(Get-WebBinding -Name $SiteName -Protocol http)
if ($RemoveHttpBinding -and $http.Count -gt 0) {
    $other = @($all | Where-Object { $_.path -notmatch '_(CES|CEP)_(Kerberos|UsernamePassword|Certificate)$' } | ForEach-Object { 'application ' + $_.path })
    $other += @(Get-WebVirtualDirectory -Site $SiteName | ForEach-Object { 'virtual directory ' + $_.path })
    $root = [Environment]::ExpandEnvironmentVariables((Get-Item ('IIS:\Sites\{0}' -f $SiteName)).physicalPath)
    $other += @(Get-ChildItem -LiteralPath $root -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin @('iisstart.htm', 'iisstart.png', 'aspnet_client', 'web.config') } | ForEach-Object { 'file ' + $_.Name })
    if ($other.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the site {0} serves other content as well ({1}): removing its HTTP binding would stop that too. Run the script without -RemoveHttpBinding (CES and CEP then require SSL while HTTP stays for the rest). Nothing was changed.' -f $SiteName, ($other -join ', ')) }
}
$state = @(); $wrong = 0
foreach ($a in $apps) {
    $loc = $SiteName + $a.path; $ssl = Get-Ssl $loc; $ep = Get-Epa $loc; $pe = @(Get-Pe $a.PhysicalPath)
    $bad1 = ($ep -ne 'Require' -or $ssl -notmatch '\bSsl\b' -or $pe.Count -eq 0 -or @($pe | Where-Object { $_ -ne 'Always' }).Count -gt 0)
    $state += [pscustomobject]@{ Path = $a.path; Loc = $loc; Ssl = $ssl; Epa = $ep; Pe = ($pe -join ','); Dir = $a.PhysicalPath; Wrong = $bad1 }
    Write-Output ('Before: {0}: sslFlags {1}; Extended Protection {2}; web.config policyEnforcement {3}' -f $a.path, $ssl, $ep, $(if ($pe.Count) { $pe -join ',' } else { 'not set' }))
    if ($bad1) { $wrong++ }
}
Write-Output ('Before: HTTP bindings on {0}: {1}' -f $SiteName, $(if ($http.Count) { ($http | ForEach-Object { $_.bindingInformation }) -join ', ' } else { 'none' }))
if ($wrong -eq 0 -and ($http.Count -eq 0 -or -not $RemoveHttpBinding)) { Exit-Result 0 'Result: nothing to do - Require SSL, Extended Protection Required and web.config Always on every Windows sign-in application.' }
$probe = 'https://{0}{1}/service.svc' -f $HostName, $apps[0].path
if ((Get-Answer $probe).Code -lt 0) { Exit-Result 1 ('Result: not fixed - HTTPS does not answer at {0} with a trusted certificate: repair HTTPS first (or give -HostName the name the certificate covers). Nothing was changed.' -f $probe) }
# 2. Backup: a copy of the IIS configuration, every web.config, the old values.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -LiteralPath (Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config') -Destination $BackupPath
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
$undoSteps = New-Object System.Collections.Generic.List[string]
foreach ($s in @($state | Where-Object { $_.Wrong })) {
    $copy = Join-Path $BackupPath ($s.Path.Trim('/') + '.web.config')
    Copy-Item -LiteralPath (Join-Path $s.Dir 'web.config') -Destination $copy
    if (-not (Test-Path -LiteralPath $copy)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
    $undoSteps.Add(('& {0} set config {1} /section:system.webServer/security/access /sslFlags:"{2}" /commit:apphost' -f (Get-Literal $appcmd), (Get-Literal $s.Loc), $s.Ssl))
    $undoSteps.Add(('& {0} set config {1} -section:{2} /extendedProtection.tokenChecking:"{3}" /commit:apphost' -f (Get-Literal $appcmd), (Get-Literal $s.Loc), $win, $s.Epa))
    $undoSteps.Add(('Copy-Item -LiteralPath {0} -Destination {1} -Force' -f (Get-Literal $copy), (Get-Literal (Join-Path $s.Dir 'web.config'))))
}
$state | Format-List | Out-File (Join-Path $BackupPath 'state-before.txt')
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change, only where it is not right yet: Require SSL, Extended Protection Required and web.config Always on each Windows sign-in
# application (an application already right is not touched, so it does not restart); HTTP only with -RemoveHttpBinding.
if ($undoSteps.Count -gt 0) { $undo = 'Undo: ' + ($undoSteps -join '; ') }
$changed = $true
foreach ($s in @($state | Where-Object { $_.Wrong })) {
    if ($s.Ssl -notmatch '\bSsl\b') { & $appcmd set config $s.Loc -section:system.webServer/security/access /sslFlags:'Ssl, Ssl128' /commit:apphost | Out-Null; if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - IIS did not accept "Require SSL" on {0}: put the old state back with the undo line below; its copy is in {1}.' -f $s.Path, $BackupPath) } }
    if ($s.Epa -ne 'Require') { & $appcmd set config $s.Loc -section:$win /extendedProtection.tokenChecking:Require /commit:apphost | Out-Null; if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - IIS did not accept Extended Protection (Required) on {0}: put the old state back with the undo line below; its copy is in {1}.' -f $s.Path, $BackupPath) } }
    $f = Join-Path $s.Dir 'web.config'
    $x = [xml](Get-Content $f -Raw); $edited = $false
    foreach ($t in @($x.SelectNodes("//binding[security/transport/@clientCredentialType='Windows']/security/transport"))) {
        $n = $t.SelectSingleNode('extendedProtectionPolicy')
        if ($null -eq $n) { $n = $x.CreateElement('extendedProtectionPolicy'); [void]$t.AppendChild($n) }
        if ($n.GetAttribute('policyEnforcement') -ne 'Always') { $n.SetAttribute('policyEnforcement', 'Always'); $edited = $true }
    }
    if ($edited) { $x.Save($f) }
    Write-Output ('{0}: Require SSL, Extended Protection Required, web.config Always' -f $s.Path)
}
if ($RemoveHttpBinding) {
    # Each binding by its exact name, as IIS itself writes it (address:port:host name). Remove-WebBinding reads "*" and "[ ]" as patterns: it
    # cannot find an IPv6 binding, and "*:80:" could mean more than one.
    foreach ($info in @($http | ForEach-Object { [string]$_.bindingInformation })) {
        $element = "bindings.[protocol='http',bindingInformation='{0}']" -f $info
        & $appcmd set site ('/site.name:' + $SiteName) ('/-' + $element) | Out-Null
        if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - IIS did not remove the HTTP binding {0}: put the old state back with the undo line below; its copy is in {1}.' -f $info, $BackupPath) }
        $undoSteps.Add(('& {0} set site {1} {2}' -f (Get-Literal $appcmd), (Get-Literal ('/site.name:' + $SiteName)), (Get-Literal ('/+' + $element))))
        $undo = 'Undo: ' + ($undoSteps -join '; ')
        Write-Output ('Removed HTTP binding {0}' -f $info)
    }
    $fw = @(Get-NetFirewallRule -Name 'IIS-WebServerRole-HTTP-In-TCP' -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' })
    if ($fw.Count -gt 0 -and @(Get-WebBinding -Protocol http).Count -eq 0) { $fw | Disable-NetFirewallRule; $undoSteps.Add(('Enable-NetFirewallRule -Name {0}' -f (Get-Literal $fwName))); Write-Output ('Windows Firewall: rule {0} turned off (no site on this server keeps an HTTP binding)' -f $fwName) }
    elseif ($fw.Count -gt 0) { Write-Output ('Windows Firewall: rule {0} left on: another site on this server still uses HTTP' -f $fwName) }
}
if ($undoSteps.Count -gt 0) { $undo = 'Undo: ' + ($undoSteps -join '; ') }
Start-Sleep -Seconds 3
# 4. Verify: settings read back; no Windows sign-in over HTTP; HTTPS answers.
$bad = 0
foreach ($s in $state) {
    $ssl2 = Get-Ssl $s.Loc; $ep2 = Get-Epa $s.Loc; $pe2 = @(Get-Pe $s.Dir)
    $h = Get-Answer ('http://{0}{1}/service.svc' -f $HostName, $s.Path); $sa = Get-Answer ('https://{0}{1}/service.svc' -f $HostName, $s.Path)
    Write-Output ('After: {0}: sslFlags {1}; Extended Protection {2}; web.config {3}; HTTP -> {4}{5}; HTTPS -> {6}' -f $s.Path, $ssl2, $ep2, ($pe2 -join ','), $h.Code, $(if ($h.Auth) { ' with sign-in ' + $h.Auth } else { '' }), $sa.Code)
    if ($ssl2 -notmatch '\bSsl\b' -or $ep2 -ne 'Require' -or $pe2.Count -eq 0 -or @($pe2 | Where-Object { $_ -ne 'Always' }).Count -gt 0 -or ($h.Code -eq 401 -and $h.Auth) -or $sa.Code -lt 0) { $bad++ }
}
if ($RemoveHttpBinding -and @(Get-WebBinding -Name $SiteName -Protocol http).Count -gt 0) { $bad++ }
if ($bad -gt 0) { Exit-Result 2 ('Result: stopped partway - an application still offers Windows sign-in over HTTP, lacks a setting, or HTTPS stopped answering: put the old state back with the undo line below; its copy is in {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - Windows sign-in to the enrollment web services needs HTTPS with Extended Protection{0}.' -f $(if ($RemoveHttpBinding) { '; the site has no HTTP binding' } else { '; HTTP bindings were kept' }))
```

### RP-35: Publish a template on its CA again (`Publish-TemplateOnCa.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`template-unpublished-in-use`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `template-unpublished-in-use`; class Repair
- Applies to:        topic `LOCAL_CERT_TEMPLATE_UNPUBLISHED`.
- Where to run:      On a domain-joined management computer, in Windows PowerShell 5.1, as that account.
- Rights needed:     Enterprise Admin (or an account allowed to write the CA's Enrollment Services object in the Configuration partition).
- Why it happens:    The template was removed from the CA's "Certificate Templates" list during a clean-up or a migration, or by mistake, while certificates from it were still in use.
- Why the fix works: A CA issues and renews only templates on its list, which it reads from the certificateTemplates attribute of its Enrollment Services object; putting the name back lets clients renew and enrol again once the CA has reloaded its list.
- Safety:            It refuses a template name that has no template object, a CA that has no Enrollment Services object, a template whose settings match a risk pattern the health check reports (ESC1, ESC2, ESC3, ESC9, ESC13, ESC15) unless every request needs approval or a signature, and a template that a broad group may change (ESC4). It adds only that one name and records the list before the change. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-CAName` (required): The CA that should issue the template (its Enrollment Services object's name); the finding names the template, not the CA. · `-TemplateName` (required): The template's name (cn), from the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-35-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the record of the list before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when the name is on the list; a second run says "Result: nothing to do". Then run the health check: "cannot be renewed: its template ... is published by no Enterprise CA" is gone.
- How to undo:       Run the line the script printed after "Undo:": it takes the name off the CA's list again.
- Risk:              Medium: it makes a template available for enrollment at the CA again, with its own permissions. It refuses a template that matches a risk pattern (ESC1, ESC2, ESC3, ESC4, ESC9, ESC13, ESC15); whether a template was unpublished on purpose (superseded) is for its owner to judge.
- Restart impact:    None: the CA picks the change up within minutes; a restart of Certificate Services (about 2 seconds) applies it at once.
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Warning NOT_CONFIGURED with the confirmed cause, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (the printed undo line run (exit 0, the name taken off the CA list again), the fault back; refused with exit code 1 and nothing changed for an ESC1-like template and for a name with no template object; fixed (exit 0, 4 to 5 names); fixed again (exit 0); a second run said nothing to do (exit 0); the list equal to the saved one (5 names); final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run (the name taken off the CA list again), then the script again; a second run said nothing to do; an ESC1-like template refused; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back and detected again, then the script again; a second run said nothing to do; refused a template that matches ESC1 (nothing changed))
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Warning `NOT_CONFIGURED`, topic `LOCAL_CERT_TEMPLATE_UNPUBLISHED` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (the name removed again (the same action as the inject), then the script again; it refused a name without a template object)

```powershell
<#
Fix: a certificate template that certificates in use come from is published by no Enterprise CA (it was taken off the CA's list), so those
certificates cannot be renewed and new requests for it fail (fix script RP-35).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (or an account allowed to write the CA's
Enrollment Services object in the Configuration partition).
Example: .\Publish-TemplateOnCa.ps1 -CAName Example-Sub-CA2 -TemplateName Example-CrossForestAuth

Why the fault happens: the template was removed from the CA's "Certificate Templates" list during a clean-up or a migration, or by
mistake, while certificates from it were still in use.
Why the fix works: a CA issues (and renews) only templates on its list, which it reads from the certificateTemplates attribute of its
Enrollment Services object in Active Directory; putting the name back lets clients renew and enrol again once the CA has reloaded its
template list (within minutes, or at once after a restart of Certificate Services).
Safety: the script refuses a template name that has no template object in Active Directory, a CA that has no Enrollment Services object,
a template that matches a risk pattern the health check reports (ESC1, ESC2, ESC3, ESC9, ESC13, ESC15) unless every request needs approval or
a signature, and a template that a broad group may change (ESC4); it changes only that one attribute by adding one name, and records the list
before the change.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the list before the change, and the printed undo line takes the name off again).
Undo: the script prints the exact command at the end ("Undo: ..."): it takes the name off the CA's list again.
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name).
    [Parameter(Mandatory = $true)][string]$CAName,
    # The template's name (cn), as the finding shows it.
    [Parameter(Mandatory = $true)][string]$TemplateName,
    # Folder for the record of the list before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-35-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
$esDn = 'CN={0},CN=Enrollment Services,{1}' -f $CAName, $pks
$tDn = 'CN={0},CN=Certificate Templates,{1}' -f $TemplateName, $pks
# 1. Precheck (read-only).
if (-not [ADSI]::Exists('LDAP://' + $esDn)) { Exit-Result 1 ('Result: not fixed - no Enrollment Services object {0}. Nothing was changed.' -f $CAName) }
if (-not [ADSI]::Exists('LDAP://' + $tDn)) { Exit-Result 1 ('Result: not fixed - no certificate template object {0} in Active Directory: check the name (the template''s cn, not its display name). Nothing was changed.' -f $TemplateName) }
# The template must not match a known risk pattern (the patterns the health check reports). Stricter than the health
# check: a pattern counts here whoever may enrol, because publishing offers the template to everyone its own permissions allow.
#   ESC1 the requester supplies the subject of a certificate that can sign in; ESC2 any purpose, or no purpose given; ESC3 a certificate
#   request agent; ESC9 no security extension on a certificate that can sign in; ESC13 an issuance policy linked to a group; ESC15 a
#   schema version 1 template whose requester supplies the subject: each unless every request needs a CA manager's approval or an
#   authorized signature. ESC4 a broad group may change the template itself: always refused (approval does not help).
$t = [ADSI]('LDAP://' + $tDn)
$nameFlag = [int]$t.Properties['msPKI-Certificate-Name-Flag'].Value; $enrollFlag = [int]$t.Properties['msPKI-Enrollment-Flag'].Value; $ra = [int]$t.Properties['msPKI-RA-Signature'].Value
$schema = [int]$t.Properties['msPKI-Template-Schema-Version'].Value
$ekus = @($t.Properties['msPKI-Certificate-Application-Policy'] | ForEach-Object { [string]$_ }); if ($ekus.Count -eq 0) { $ekus = @($t.Properties['pKIExtendedKeyUsage'] | ForEach-Object { [string]$_ }) }
$signIn = @($ekus | Where-Object { $_ -in @('1.3.6.1.5.5.7.3.2', '1.3.6.1.5.2.3.4', '1.3.6.1.4.1.311.20.2.2', '2.5.29.37.0') }).Count -gt 0
$patterns = @()
if (($nameFlag -band 1) -ne 0 -and ($signIn -or $ekus.Count -eq 0)) { $patterns += 'ESC1 (the requester supplies the subject of a certificate that can sign in)' }
if ($ekus.Count -eq 0 -or $ekus -contains '2.5.29.37.0') { $patterns += 'ESC2 (any purpose, or no purpose given)' }
if ($ekus -contains '1.3.6.1.4.1.311.20.2.1') { $patterns += 'ESC3 (certificate request agent)' }
if (($enrollFlag -band 0x80000) -ne 0 -and ($signIn -or $ekus.Count -eq 0)) { $patterns += 'ESC9 (no security extension on a certificate that can sign in)' }
if ($schema -eq 1 -and ($nameFlag -band 1) -ne 0) { $patterns += 'ESC15 (a schema version 1 template whose requester supplies the subject)' }
foreach ($pol in @($t.Properties['msPKI-Certificate-Policy'] | ForEach-Object { [string]$_ } | Where-Object { $_ -match '^[0-9.]+$' })) {
    $s = New-Object System.DirectoryServices.DirectorySearcher([ADSI]('LDAP://CN=OID,' + $pks), ('(&(msPKI-Cert-Template-OID={0})(msDS-OIDToGroupLink=*))' -f $pol))
    if ($null -ne $s.FindOne()) { $patterns += ('ESC13 (the issuance policy {0} is linked to a group)' -f $pol) }
}
if ($patterns.Count -gt 0 -and ($enrollFlag -band 2) -eq 0 -and $ra -eq 0) { Exit-Result 1 ('Result: not fixed - {0} matches a risk pattern: {1}. Publishing it would offer that to everyone who may enrol: review the template first. Nothing was changed.' -f $TemplateName, ($patterns -join '; ')) }
$broad = { param([string]$sid) $sid -in @('S-1-1-0', 'S-1-5-11', 'S-1-5-32-545') -or $sid -match '^S-1-5-21-\d+-\d+-\d+-(513|515)$' }
# A write right is full control (every bit of 0xF01FF), write-DACL (0x40000), write-owner (0x80000), or a write to properties (0x20) that
# covers all of them or one that decides what a certificate may be used for (the same attributes the health check counts). The rights
# are compared bit by bit: GenericRead and the Enroll entry share bits with the composite values GenericAll and GenericWrite.
$sensitiveIds = @('ea1dddc4-60ff-416e-8cc0-17cee534bce7', 'd15ef7d8-f226-46db-ae79-b34e560bd12c', 'fe17e04b-937d-4f7e-8e0e-9292c8d5683e',
    'bab04ac2-0435-4709-9307-28380e7c7001', '18976af6-3b9e-11d2-90cc-00c04fd91ab1', 'dbd90548-aa37-4202-9966-8c537ba5ce32',
    '3c91fbbf-4773-4ccd-a87b-85d53e7bcf6a', 'd546ae22-0951-4d47-817e-1c9f96faad46', '38942346-cc5b-424b-a7d8-6ffd12029c5f',
    'e96a63f5-417f-46d3-be52-db7703c503df')
$esc4 = @($t.ObjectSecurity.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | Where-Object {
        $aceMask = [int64]$_.ActiveDirectoryRights; $aceObject = ([string]$_.ObjectType).ToLowerInvariant()
        $_.AccessControlType -eq 'Allow' -and ($_.PropagationFlags -band [System.Security.AccessControl.PropagationFlags]::InheritOnly) -eq 0 -and
        (& $broad ([string]$_.IdentityReference)) -and (
            ($aceMask -band 0xF01FF) -eq 0xF01FF -or ($aceMask -band 0xC0000) -ne 0 -or
            (($aceMask -band 0x20) -ne 0 -and ($_.ObjectType -eq [guid]::Empty -or $sensitiveIds -contains $aceObject))) } |
    ForEach-Object { [string]$_.IdentityReference } | Select-Object -Unique)
if ($esc4.Count -gt 0) { Exit-Result 1 ('Result: not fixed - {0} matches a risk pattern: ESC4 (a broad group may change the template itself: {1}). Fix the template''s permissions first. Nothing was changed.' -f $TemplateName, ($esc4 -join ', ')) }
$e = [ADSI]('LDAP://' + $esDn)
$list = @($e.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('Before: {0} publishes {1} template(s): {2}' -f $CAName, $list.Count, ($list -join ', '))
if (@($list | Where-Object { $_ -ieq $TemplateName }).Count -gt 0) { Exit-Result 0 ('Result: nothing to do - {0} already publishes {1}.' -f $CAName, $TemplateName) }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($backupSid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($backupSid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$list | Out-File (Join-Path $BackupPath ('certificateTemplates-{0}.txt' -f $CAName))
if (-not (Test-Path (Join-Path $BackupPath ('certificateTemplates-{0}.txt' -f $CAName)))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup: {0}' -f (Join-Path $BackupPath ('certificateTemplates-{0}.txt' -f $CAName)))
$undo = "Undo: `$a = [adsi]'LDAP://{0}'; [void]`$a.Properties['certificateTemplates'].Remove('{1}'); `$a.CommitChanges()" -f ($esDn -replace "'", "''"), $TemplateName
# 3. Change.
$changed = $true
[void]$e.Properties['certificateTemplates'].Add($TemplateName); $e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('certificateTemplates'))
$now = @($e.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('After: {0} publishes {1} template(s)' -f $CAName, $now.Count)
if (@($now | Where-Object { $_ -ieq $TemplateName }).Count -ne 1) { Exit-Result 2 ('Result: stopped partway - the name is not on the list after the change. The list before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} publishes {1} again. The CA picks the change up within minutes (a restart of Certificate Services applies it at once); then renew or enrol.' -f $CAName, $TemplateName)
```

### RP-36: Let the CA accept key-based renewals (renew on behalf of another subject) (`Fix-CaRenewOnBehalfFlag.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ca-kbr-flag-missing`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-kbr-flag-missing`; class Repair
- Applies to:        topic `CA_KBR_FLAG_MISSING`.
- Where to run:      On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window. Afterwards run RP-28 -Recycle on the CES server.
- Rights needed:     Local administrator (CA administrator) on the CA host.
- Why it happens:    The flag was never set when key-based renewal was built, or it was lost when the policy module settings were reset, the CA was restored from an older configuration, or edit flags were cleaned up.
- Why the fix works: In key-based renewal mode CES submits each renewal in the name of the client whose existing key signed it; the CA's default policy module accepts such requests only with EDITF_ENABLERENEWONBEHALFOF (Microsoft's key-based renewal guide).
- Safety:            The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). It changes only this one flag, exports the policy module registry key first, refuses on a computer that is not a CA, and restarts Certificate Services. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-36-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the export of the policy module registry key (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when the flag is set and the CA answers after its restart; a second run says "Result: nothing to do". Then RP-28 -Recycle on the CES server, and a key-based renewal is issued; the health check's Warning is gone (administrator run).
- How to undo:       Run the line the script printed after "Undo:". It imports the saved policy module key and restarts Certificate Services.
- Risk:              Medium: the CA restarts, and it then accepts renewals signed by a client's existing key for templates that allow key-based renewal (which is what the published CES is for).
- Restart impact:    Restarts Certificate Services: about 2 seconds in the lab; a request or CRL signing in that moment fails and is retried.
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Finding with the confirmed cause in the administrator run, old and new build (a standard user gets "needs rights" for CA-side settings)) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (on the sub CA host: refused with exit code 1 and nothing changed on a computer without Certificate Services (and, for RP-09, for a default administrator and while the CA was stopped); fixed (exit 0) with the new restart (stop, start, then the CA asked every 2 seconds until it answered); the printed undo line run (exit 0, "The CA answers again."), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); every CA-side value equal to the saved baseline, Certificate Services running; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the printed undo line run (reg import of the backup, CertSvc restarted), the fault back, then the script again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; refused: a stopped CA, a host without Certificate Services, a second run)
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Warning `CONFIG_MISMATCH`, topic `CA_KBR_FLAG_MISSING` (administrator)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (the flag removed again and the CA restarted (the same action as the inject), then this script and RP-28 -Recycle; a key-based renewal failed before and was issued after)

```powershell
<#
Fix: a CES is published for key-based renewal, but its CA does not accept renewals on behalf of another subject (policy module flag
EDITF_ENABLERENEWONBEHALFOF), so every key-based renewal fails (fix script RP-36).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator (CA administrator).
Example: .\Fix-CaRenewOnBehalfFlag.ps1

Why the fault happens: the flag was never set when key-based renewal was built, or it was lost when the policy module settings were reset,
the CA was restored from an older configuration, or edit flags were cleaned up.
Why the fix works: in key-based renewal mode CES submits each renewal in the name of the client whose existing key signed it; the CA's
default policy module accepts such requests only with this flag (Microsoft's key-based renewal guide).
Safety: the script changes only this one flag, exports the policy module registry key first, and restarts Certificate Services (a few
seconds without issuance); it refuses on a computer that is not a CA.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the policy module settings before the change, and the printed undo line writes them back and restarts Certificate Services).
Undo: the script prints the exact command at the end ("Undo: ..."): it imports the saved policy module key and restarts Certificate Services.
#>
[CmdletBinding()]
param(
    # Folder for the export of the policy module registry key (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-36-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# Certificate Services: its state is read every 2 seconds for up to 60 seconds; after a restart the CA itself is asked every 2 seconds for
# up to 60 seconds (it answers a second or two after the service reports Running).
function Get-SvcState { try { return [string](Get-Service -Name CertSvc).Status } catch { return 'Unknown' } }
function Wait-SvcState([string[]]$Wanted) {
    $now = Get-SvcState
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-SvcState }
    return $now
}
function Wait-CaAnswer {
    $caName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
    for ($i = 0; $i -lt 30; $i++) {
        if ($i -gt 0) { Start-Sleep -Seconds 2 }
        certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $caName) -ping 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    return $false
}
function Restart-CaService {
    try { (Get-Service -Name CertSvc).Stop() } catch { }
    $now = Wait-SvcState @('Stopped')
    if ($now -ne 'Stopped') { return ('Certificate Services did not stop within 60 seconds (state: {0}).' -f $now) }
    try { (Get-Service -Name CertSvc).Start() } catch { }
    $now = Wait-SvcState @('Running')
    if ($now -ne 'Running') { return ('Certificate Services is {0}, not Running, 60 seconds after the start; see the Application log (source CertificationAuthority).' -f $now) }
    if (-not (Wait-CaAnswer)) { return 'Certificate Services runs but the CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).' }
    return ''
}
$flag = 0x04000000
# 1. Precheck (read-only).
$cfgKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'
if (-not (Test-Path $cfgKey) -or -not (Get-Service CertSvc -ErrorAction SilentlyContinue)) { Exit-Result 1 'Result: not fixed - this computer is not a CA host (no Certificate Services configuration). Nothing was changed.' }
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): this script restarts it, which would start a CA that may be stopped on purpose. Start the CA first if it should run, then run the script again. Nothing was changed.' -f $svcState) }
$ca = (Get-ItemProperty $cfgKey).Active
$pm = (Get-ItemProperty ('{0}\{1}\PolicyModules' -f $cfgKey, $ca)).Active
$polKey = '{0}\{1}\PolicyModules\{2}' -f $cfgKey, $ca, $pm
if ($pm -ne 'CertificateAuthority_MicrosoftDefault.Policy') { Exit-Result 1 ('Result: not fixed - the active policy module of this CA is {0}, which is not the Microsoft default policy module this script changes. Nothing was changed.' -f $pm) }
$ef = [int64](Get-ItemProperty $polKey).EditFlags
Write-Output ('Before: CA {0}, policy module {1}, EditFlags 0x{2:X}; EDITF_ENABLERENEWONBEHALFOF set: {3}' -f $ca, $pm, $ef, (($ef -band $flag) -ne 0))
if (($ef -band $flag) -ne 0) { Exit-Result 0 'Result: nothing to do - the CA accepts renewals on behalf of another subject.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$reg = Join-Path $BackupPath 'policy-module.reg'
& reg.exe export ($polKey -replace '^HKLM:', 'HKLM') $reg /y | Out-Null
if (-not (Test-Path $reg)) { Exit-Result 1 'Result: not fixed - the registry export failed; nothing was changed.' }
Write-Output ('Backup: {0}' -f $reg)
$undo = 'Undo: reg.exe import "{0}"; Restart-Service -Name CertSvc; $ok = $false; for ($i = 0; $i -lt 30 -and -not $ok; $i++) {{ Start-Sleep -Seconds 2; certutil -config (''{{0}}\{{1}}'' -f $env:COMPUTERNAME, (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'').Active) -ping 2>&1 | Out-Null; $ok = ($LASTEXITCODE -eq 0) }}; if ($ok) {{ ''The CA answers again.'' }} else {{ ''The CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).'' }}' -f $reg
# 3. Change (certutil writes the value the CA reads), then restart the CA so it reads its policy again.
$changed = $true
& certutil.exe -setreg policy\EditFlags +EDITF_ENABLERENEWONBEHALFOF | Out-Null
$restartProblem = Restart-CaService
if ($restartProblem) { Exit-Result 2 ('Result: stopped partway - the change is made, but {0} The state before the change is in {1}.' -f $restartProblem, $BackupPath) }
# 4. Verify.
$ef2 = [int64](Get-ItemProperty $polKey).EditFlags
Write-Output ('After: EditFlags 0x{0:X}; EDITF_ENABLERENEWONBEHALFOF set: {1}; the CA answers again' -f $ef2, (($ef2 -band $flag) -ne 0))
if (($ef2 -band $flag) -eq 0) { Exit-Result 2 ('Result: stopped partway - the flag is not set after the change. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the CA accepts key-based renewals again. On the CES server run Fix-EnrollmentWebPools.ps1 -Recycle (a renewal-only CES keeps what it read from the CA at its start), then renew.'
```

### RP-37: Remove the Enrollment Services object of a retired CA (`Remove-RetiredCaEnrollmentObject.ps1`)
- Offered by the product: yes ("Copy fix script", after you type the name of the CA), only on a finding whose run confirmed the cause it repairs (`ca-host-retired`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-host-retired`; class Removal
- Applies to:        `DNS_FAIL`, category `StaleRef`, topic `STALE_CA_OBJECT`; or `TCP_FAIL`, category `StaleRef`, topic `STALE_CA_OBJECT`; or `TIMEOUT`, category `StaleRef`, topic `STALE_CA_OBJECT`; or `STALE_REFERENCE`, category `StaleRef`, topic `STALE_CA_OBJECT`.
- Where to run:      On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Run it last: the removal scripts of the CA's AIA, CDP, KRA and NTAuth entries read the host name in this object.
- Rights needed:     Enterprise Admin (the object is in the Configuration partition).
- Why it happens:    The CA's server was removed or rebuilt without uninstalling the role (uninstalling removes this object), or the object came back from an old backup.
- Why the fix works: Clients and the enrollment policy service list Enterprise CAs from CN=Enrollment Services; without the object nobody is sent to the dead host, and its template list and CES addresses go with it.
- Safety:            It acts only when the host that the object names is proven gone (the DNS servers of its own domain have no such name and the directory has no computer account for it); "this computer cannot resolve or reach it" is never enough. It refuses while the CA still has an AIA or KRA object, CDP objects or its certificate in NTAuthCertificates (their removal scripts read the host name in this object, so it goes last). It writes every value of the object and its owner, group and access list (and its audit list when readable) to files before it deletes the one object, and names what no undo can give back. The CA name is escaped in every directory path (RFC 4514). Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-CAName` (required): The CA's name (the Enrollment Services object's name), from the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-37-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the export of the object (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when the object is gone; a second run says "Result: nothing to do". Then run the health check: the CA and its "registered in AD, but its host does not answer" finding are gone.
- How to undo:       Run the line the script printed after "Undo:": it re-creates the object from the backup with every value it held and its owner, group and access list (and its audit list when the account that ran the script could read it). No undo can give back what the directory sets itself for a new object: its GUID and its creation and change stamps; the script names them before it changes anything. A tool that remembered the object by its GUID must look it up again.
- Risk:              High: it deletes the object that makes clients see an Enterprise CA. It acts only when the host is proven gone; a CA that is only switched off, behind a firewall or missing from DNS is refused.
- Restart impact:    None: nothing restarts; clients read the directory again at their next refresh.
- Proven in lab (FIX-5): inject 2026-12-26 · detect 2026-12-26 (both accounts, Confirmed with the cause) · fix 2026-12-26 · verify 2026-12-26 · undo 2026-12-26 (test objects of one invented CA only (its Enterprise CA, AIA and KRA objects, two CRL containers as after a move, one NTAuth value): both accounts saw the cause confirmed while its newest CRL was overdue, and no cause while it was current; refused (exit 1, nothing changed) while the newest CRL was current, and while the other entries of the CA remained; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo gave everything back (all five containers hash-equal); fixed again (exit 0); in the end the five containers were hash-equal to before)
- Earlier sessions:
  - Proven in lab (LAB-7): inject 2026-12-23 · detect 2026-12-23 (both accounts, Confirmed with the cause) · fix 2026-12-23 · verify 2026-12-23 · undo 2026-12-23 (test values only: the entry of an invented CA in Enrollment Services and its certificate in NTAuth; both accounts saw the cause confirmed; refused with exit code 1 and nothing changed while the certificate was in NTAuthCertificates; fixed (exit 0) after RP-41 had taken it out; a second run said nothing to do (exit 0); the printed undo re-created the object hash-equal (every value, owner, access list); fixed again (exit 0); both containers hash-equal to before, final runs of both accounts equal to the baseline)
  - Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (ghost CA (test objects only); refused with exit code 1 while its AIA, CDP and KRA objects remained and while its host name pointed at a live computer; both accounts saw the cause confirmed; fixed (exit 0); the printed undo re-created the Enrollment Services object hash-equal (eight values, owner, access list, audit list); fixed again (exit 0); a second run said nothing to do (exit 0); test objects removed, the Public Key Services subtree equal to before; the refusal while its certificate is in NTAuthCertificates was not part of the cycle)
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (ghost CA (test objects only); refused while its AIA, CDP and KRA objects remained; the printed undo re-created the Enrollment Services object with its values and access list; fixed again; a second run said nothing to do; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (on test objects of a nonexistent CA: the printed undo line re-created the object with its values and access list, the fault back and detected again (Confirmed, ca-host-retired), then the script again; a second run said nothing to do; refused the live sub CA pointed at by hand, also while this computer could not resolve it; the product offered nothing for that live CA)
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Warning `DNS_FAIL`, topic `STALE_CA_OBJECT` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (the object re-created from the export (ADSI), then the script again; it refused a live Enterprise CA)

```powershell
<#
Fix: the Enrollment Services object of a retired CA (its host no longer exists) is still in Active Directory: clients still see it as an
Enterprise CA (fix script RP-37).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the object is in the Configuration partition).
Example: .\Remove-RetiredCaEnrollmentObject.ps1 -CAName Example-Old-CA

Why the fault happens: a CA host that was switched off or rebuilt without uninstalling the role leaves its Enrollment Services object.
Why the fix works: the object is what makes clients offer and contact the CA; once the CA is gone, removing it ends the failed attempts.
Safety: it acts only when the host that the object names is proven gone (the DNS servers of its own domain have no such name and the
directory has no computer account for it; "this computer cannot resolve or reach it" is never enough). It refuses while the CA still
has an AIA or KRA object, CDP objects or a certificate (an earlier one too) in NTAuthCertificates: their removal scripts read the host name here, so this
object goes last. It writes every value of the object and its security descriptor to files first.
What it proves: that the server is gone, and that the directory shows no sign of life of the CA itself. A CA can be moved to another server
with its name and its key, and then it is alive. So the script reads when the CRLs of this CA in the directory were signed, and which CA
certificates it signed. It stops when one was signed after the day you give with -ServerGoneSince, when a current CRL stands under a
server that is not proven gone, and while the newest CRL is not overdue (unless you confirm with -LastCrlConfirmed that the CA was not
moved). It does not see a CRL that is published only on a web server: the health check reads those.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every value, and the printed undo line gives the object back).
Undo: the script prints the exact command at the end ("Undo: ..."): it re-creates the object from the backup with every value and its
owner, group and access list (and its audit list when this account could read it). Before it changes anything, the script names what no
undo can give back (the GUID and the creation and change stamps that the directory sets itself).
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name, or its display name), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.
    [Nullable[datetime]]$ServerGoneSince,
    # Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is
    # not overdue).
    [switch]$LastCrlConfirmed,
    # Folder for the export of the object (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-37-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
# Proof of retirement: the same two facts the health check reads, never "this computer cannot resolve or reach
# it". 1. The DNS servers of the host's own domain (its domain controllers, at most three), asked directly, each one that answers says
# the name does not exist (DNS error 9003, the same in every display language), and at least one answers. 2. The global catalog holds
# no computer account with that DNS host name or HOST/ name, and the same search finds a domain controller's own account (an account
# that cannot see computer accounts proves nothing by finding none).
function Get-RetirementProof([string]$HostName) {
    $lines = New-Object System.Collections.ArrayList
    $h = ([string]$HostName).Trim().TrimEnd('.').ToLowerInvariant()
    $no = { param($why) [void]$lines.Add($why); return [pscustomobject]@{ Proven = $false; Lines = @($lines) } }
    if ($h -notmatch '^[a-z0-9-]+(\.[a-z0-9-]+)+$') { return (& $no ('"{0}" is not a DNS host name' -f $HostName)) }
    $dom = $h.Substring($h.IndexOf('.') + 1)
    $forest = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest()
    $d = @($forest.Domains | Where-Object { $_.Name -ieq $dom })
    if ($d.Count -eq 0) { return (& $no ('{0} is not a domain of this forest, so its DNS servers are not known' -f $dom)) }
    # A domain whose controllers cannot be listed, or that lists none, proves nothing (and must not stop the script with an error).
    $dcs = @()
    try { $dcs = @($d[0].DomainControllers | Select-Object -First 3 | ForEach-Object { [string]$_.Name } | Where-Object { $_ }) } catch { return (& $no ('the domain controllers of {0} could not be listed ({1})' -f $dom, $_.Exception.Message)) }
    if ($dcs.Count -eq 0) { return (& $no ('the domain {0} lists no domain controller, so its DNS servers cannot be asked' -f $dom)) }
    $nx = 0; $exists = 0
    foreach ($dc in $dcs) {
        try {
            $r = @(Resolve-DnsName -Name $h -Type A -Server $dc -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop)
            $exists++; [void]$lines.Add(('DNS server {0}: the name exists' -f $dc))
        }
        catch {
            if ($_.Exception.NativeErrorCode -eq 9003) { $nx++; [void]$lines.Add(('DNS server {0}: no such name' -f $dc)) }
            else { [void]$lines.Add(('DNS server {0}: no usable answer ({1})' -f $dc, $_.Exception.Message)) }
        }
    }
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $h))
    $acc = @($s.FindAll())
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(dNSHostName={0}))' -f $dcs[0].ToLowerInvariant()))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} computer account(s) named {1}; the domain controller''s own account {2}' -f $acc.Count, $h, $(if ($seen -gt 0) { 'found (the search sees computer accounts)' } else { 'NOT found (the search proves nothing)' })))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $acc.Count -eq 0 -and $seen -gt 0)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
# A sign of life of the CA itself. The proof above is about the server only: a CA can move to another server with its name and its key,
# and then it is alive. Read here, from the directory: every CRL kept for this CA name, under every host container, and every CA
# certificate that names this CA as its issuer. A CRL counts by its name alone, without a check of its signature: a wrong one can only
# stop this script. A CRL that is published only on a web server is not seen here; the health check reads those addresses.
function Read-DerItem([byte[]]$B, [int]$At) {
    $len = [int]$B[$At + 1]; $s = $At + 2
    if ($len -ge 128) { $n = $len - 128; $len = 0; for ($i = 0; $i -lt $n; $i++) { $len = $len * 256 + $B[$s + $i] }; $s += $n }
    return [pscustomobject]@{ Tag = [int]$B[$At]; Start = $s; End = $s + $len }
}
function ConvertFrom-DerTime([byte[]]$B, $Item) {
    $t = [Text.Encoding]::ASCII.GetString($B, $Item.Start, $Item.End - $Item.Start)
    if ($Item.Tag -eq 0x17) { $t = $(if ([int]$t.Substring(0, 2) -lt 50) { '20' } else { '19' }) + $t }
    return [datetime]::ParseExact($t.Substring(0, 14), 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal')
}
# When a CRL was signed, and when the next one is due (its "next CRL publish" time, else the end of its validity).
function Get-CrlDate([byte[]]$Crl) {
    $tbs = Read-DerItem $Crl (Read-DerItem $Crl 0).Start
    $p = $tbs.Start; $times = @()
    while ($p -lt $tbs.End) { $x = Read-DerItem $Crl $p; if ($x.Tag -eq 0x17 -or $x.Tag -eq 0x18) { $times += (ConvertFrom-DerTime $Crl $x) } elseif ($times.Count -gt 0) { break }; $p = $x.End }
    if ($times.Count -eq 0) { return $null }
    $due = $(if ($times.Count -gt 1) { $times[1] } else { [datetime]::MaxValue })
    $from = [math]::Max(0, $Crl.Length - 8192)
    $i = [BitConverter]::ToString($Crl, $from).IndexOf('06-09-2B-06-01-04-01-82-37-15-04-04-')
    if ($i -ge 0) { $o = Read-DerItem $Crl ($from + $i / 3 + 11); $due = ConvertFrom-DerTime $Crl (Read-DerItem $Crl $o.Start) }
    return [pscustomobject]@{ Signed = $times[0]; Due = $due }
}
# The proof of Get-RetirementProof for a server of which only the short name is known (a CRL container is named that way): in every
# domain of the forest.
function Get-ShortNameProof([string]$ShortName) {
    $lines = New-Object System.Collections.ArrayList; $all = $true
    foreach ($dm in @([DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains)) {
        $pf = Get-RetirementProof ('{0}.{1}' -f $ShortName, $dm.Name)
        foreach ($l in $pf.Lines) { [void]$lines.Add($l) }
        if (-not $pf.Proven) { $all = $false }
    }
    # A container name is cut after 15 characters: then a longer name that begins with it would be the same server.
    if ($ShortName.Length -ge 15) {
        $sl = New-Object DirectoryServices.DirectorySearcher(([ADSI]('GC://' + [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name)), ('(&(objectCategory=computer)(dNSHostName={0}*))' -f ($ShortName -replace '[^A-Za-z0-9-]', '')))
        if (@($sl.FindAll()).Count -gt 0) { $all = $false; [void]$lines.Add(('Global catalog: a computer account begins with {0}' -f $ShortName)) }
    }
    return [pscustomobject]@{ Proven = $all; Lines = @($lines) }
}
# Returns { Stop (the reason to stop, or empty); Lines (what was read) }.
function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {
    $lines = New-Object System.Collections.ArrayList; $stop = { param($why) return [pscustomobject]@{ Stop = $why; Lines = @($lines) } }
    $now = [datetime]::UtcNow; $bad = ''; $q = $CaCn -replace '\\', '\5c' -replace '\*', '\2a' -replace '\(', '\28' -replace '\)', '\29'
    $sr = New-Object DirectoryServices.DirectorySearcher(([ADSI]('LDAP://CN=CDP,' + $pks)), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f $q))
    foreach ($n in 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') { [void]$sr.PropertiesToLoad.Add($n) }
    $seen = @(foreach ($x in @($sr.FindAll())) {
        $box = ([string]$x.Properties['distinguishedname'][0] -split '(?<!\\),')[1] -replace '^CN=', ''
        foreach ($a in 'certificaterevocationlist', 'deltarevocationlist') {
            foreach ($v in @($x.Properties[$a] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 100 })) {
                try { $k = Get-CrlDate $v; if ($null -eq $k) { $bad = ('a CRL of {0} under {1} holds no date, so nothing shows whether the CA still works' -f $CaCn, $box); continue }; [pscustomobject]@{ What = ('the CRL under {0}' -f $box); Box = $box; Signed = $k.Signed; Due = $k.Due } }
                catch { $bad = ('a CRL of {0} under {1} could not be read ({2}), so nothing shows whether the CA still works' -f $CaCn, $box, $_.Exception.Message) }
            }
        }
    })
    if ($bad) { return (& $stop $bad) }
    $subjects = @($CaCertificates | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$_)).Subject } | Select-Object -Unique)
    foreach ($o in @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)) {
        foreach ($v in @($o.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })) {
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$v)
            if ($subjects -ccontains $c.Issuer -and $c.Issuer -cne $c.Subject) { $seen += [pscustomobject]@{ What = ('the certificate of {0}' -f $c.Subject); Box = ''; Signed = $c.NotBefore.ToUniversalTime(); Due = [datetime]::MinValue } }
        }
    }
    if ($seen.Count -eq 0) { [void]$lines.Add(('the directory holds no CRL of {0} and no certificate that it signed' -f $CaCn)); return (& $stop '') }
    foreach ($s in $seen) { [void]$lines.Add(('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC{2}' -f $s.What, $s.Signed, $(if ($s.Due -gt [datetime]::MinValue) { '; the next one is due on {0:yyyy-MM-dd HH:mm} UTC' -f $s.Due } else { '' }))) }
    if ($null -ne $ServerGoneSince) {
        $late = @($seen | Where-Object { $_.Signed -gt ([datetime]$ServerGoneSince).ToUniversalTime() } | Sort-Object Signed -Descending)
        if ($late.Count -gt 0) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC, after the day you gave for the loss of its server: the CA works on another server' -f $late[0].What, $late[0].Signed)) }
    }
    $current = @($seen | Where-Object { $_.Due -gt $now.AddDays(-1) } | Sort-Object Signed -Descending)
    foreach ($s in @($current | Where-Object { $_.Box -and $_.Box -ine ($CaHost -split '\.')[0] })) {
        if (-not (Get-ShortNameProof $s.Box).Proven) { return (& $stop ('the CA publishes its CRL under {0} (signed on {1:yyyy-MM-dd HH:mm} UTC), and that server is not proven gone: the CA was moved there' -f $s.Box, $s.Signed)) }
    }
    if ($current.Count -gt 0 -and -not $LastCrlConfirmed) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC and the next one is only due on {2:yyyy-MM-dd HH:mm} UTC, so nothing shows yet that the CA stopped. Wait until that day has passed: a new CRL then means that the CA works on another server. Or run again with -LastCrlConfirmed when you know that the CA was not moved' -f $current[0].What, $current[0].Signed, $current[0].Due)) }
    return (& $stop '')
}
# CA names in directory paths (RFC 4514): a name is escaped before it goes into a path, so a CA whose name holds a
# comma, a plus sign or another special character is found under its own name, never under another one.
function ConvertTo-RdnValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Value.Length; $i++) {
        $ch = $Value[$i]
        if ('\,+"<>;='.IndexOf($ch) -ge 0 -or ($i -eq 0 -and ($ch -eq '#' -or $ch -eq ' ')) -or ($i -eq $Value.Length - 1 -and $ch -eq ' ')) { [void]$sb.Append('\') }
        [void]$sb.Append($ch)
    }
    return $sb.ToString()
}
# A value inside a directory search filter (RFC 4515).
function ConvertTo-FilterValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) { if ('\*()'.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat('\{0:x2}', [int]$ch) } else { [void]$sb.Append($ch) } }
    return $sb.ToString()
}
# A distinguished name as an ADSI path (ADSI also needs a slash escaped).
function Get-AdsPath([string]$Dn) { return 'LDAP://' + $Dn.Replace('/', '\/') }
# Everything the undo needs to give an object back: its place, class and name, every value it holds, and its
# security descriptor (owner, group and access list, and the audit list when this account can read it). What no undo can give back is
# named, with the reason, before anything is changed.
$DirectorySet = [ordered]@{
    objectGUID            = 'the directory gives every new object a new GUID'
    whenCreated           = 'the directory stamps the time an object is created'
    whenChanged           = 'the directory stamps the time an object is changed'
    uSNCreated            = 'the directory numbers every creation itself'
    uSNChanged            = 'the directory numbers every change itself'
    dSCorePropagationData = 'the directory stamps it when it propagates permissions'
}
# Given back by re-creating the object with the same class and name in the same place (instanceType: the directory sets the same value).
$SameByItself = @('distinguishedName', 'name', 'cn', 'objectClass', 'instanceType', 'nTSecurityDescriptor')
function Get-UndoRecord($Entry, [string]$ParentDn, [string]$Rdn) {
    $values = New-Object System.Collections.ArrayList; $lost = [ordered]@{}; $odd = New-Object System.Collections.ArrayList
    foreach ($n in @($Entry.Properties.PropertyNames | Sort-Object)) {
        if ($SameByItself -contains $n) { continue }
        if ($DirectorySet.Contains($n)) { $lost[$n] = $DirectorySet[$n]; continue }
        $vals = @($Entry.Properties[$n])
        if (@($vals | Where-Object { $_ -is [byte[]] -or $_ -is [string] -or $_ -is [int] -or $_ -is [bool] }).Count -ne $vals.Count) { [void]$odd.Add($n); continue }
        [void]$values.Add([pscustomobject]@{ Name = $n; Values = @($vals) })
    }
    $masks = 'Owner, Group, Dacl, Sacl'; $sections = 'Owner, Group, Access, Audit'; $sddl = ''
    try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('All') } catch { $sddl = '' }
    if (-not $sddl) {
        $masks = 'Owner, Group, Dacl'; $sections = 'Owner, Group, Access'
        try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('Owner, Group, Access') } catch { $sddl = '' }
        if (-not $sddl) { Exit-Result 1 ('Result: not fixed - the security descriptor of {0},{1} could not be read, so the undo could not give it back. Nothing was changed.' -f $Rdn, $ParentDn) }
        $lost['audit list (SACL)'] = 'this account could not read it (that needs the right to manage auditing and the security log)'
    }
    $dn = '{0},{1}' -f $Rdn, $ParentDn
    return [pscustomobject]@{ Dn = $dn; Path = (Get-AdsPath $dn); ParentPath = (Get-AdsPath $ParentDn); Rdn = $Rdn.Replace('/', '\/'); Class = [string]@($Entry.Properties['objectClass'])[-1]
        Values = @($values); Sddl = $sddl; Masks = $masks; Sections = $sections; Lost = $lost; Odd = @($odd) }
}
# The certificates of one CA, by thumbprint: those in its Enterprise CA object, and each earlier one that a later one of them names itself
# (the extension "Previous CA certificate hash", 1.3.6.1.4.1.311.21.2, inside the signed certificate) or that has the same name and the
# same key. A name alone is never enough: any certificate can copy it.
function Get-CaCertificateList($Own, $Others) {
    $set = New-Object System.Collections.ArrayList; $rest = New-Object System.Collections.ArrayList
    foreach ($v in $Own) { if ($v -is [byte[]] -and $v.Length -gt 1) { [void]$set.Add((New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $v))) } }
    foreach ($v in $Others) { if ($v -is [byte[]] -and $v.Length -gt 1) { [void]$rest.Add((New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $v))) } }
    do {
        $more = @(foreach ($c in $rest) {
            if (@($set | Where-Object { $_.Thumbprint -eq $c.Thumbprint }).Count -gt 0) { continue }
            foreach ($k in $set) {
                $named = $k.Extensions['1.3.6.1.4.1.311.21.2']
                if (($null -ne $named -and ([BitConverter]::ToString($named.RawData) -replace '-', '') -eq ('0414' + $c.Thumbprint)) -or ($k.Subject -ceq $c.Subject -and $k.GetPublicKeyString() -eq $c.GetPublicKeyString())) { $c; break }
            }
        })
        foreach ($c in $more) { [void]$set.Add($c) }
    } while ($more.Count -gt 0)
    return @($set | ForEach-Object { $_.Thumbprint } | Select-Object -Unique)
}
$Kind = 'EnrollmentServices'
$parent = 'CN=Enrollment Services,{0}' -f $pks
# The object, found by the name in the finding: its display name or its directory name (AD CS stores a CA name that holds special
# characters in a sanitised form, so the two can differ). Its directory name names the CA's other objects.
$sr = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath $parent)), ('(&(objectClass=pKIEnrollmentService)(|(cn={0})(displayName={0})))' -f (ConvertTo-FilterValue $CAName)))
$sr.SearchScope = 'OneLevel'
$hits = @($sr.FindAll())
if ($hits.Count -gt 1) { Exit-Result 1 ('Result: not fixed - {0} Enterprise CA objects answer to the name {1}: give the CA''s directory name (the name of its object). Nothing was changed.' -f $hits.Count, $CAName) }
# 1. Precheck (read-only).
if ($hits.Count -eq 0) { Exit-Result 0 ('Result: nothing to do - no Enrollment Services object {0}.' -f $CAName) }
$o = $hits[0].GetDirectoryEntry()
$cn = [string]$o.Properties['cn'][0]
$rdn = 'CN=' + (ConvertTo-RdnValue $cn)
$dn = '{0},{1}' -f $rdn, $parent
$caHost = [string]$o.Properties['dNSHostName'].Value
$proof = Get-RetirementProof $caHost
foreach ($l in $proof.Lines) { Write-Output ('Proof: ' + $l) }
if (-not $proof.Proven) { Exit-Result 1 ('Result: not fixed - it is not proven that the host {0} of {1} is gone (see the lines "Proof:" above): a CA whose host only this computer cannot resolve or reach is not retired; uninstall the role on it instead. Nothing was changed.' -f $caHost, $CAName) }
$life = Get-SignOfLife $cn $caHost $o.Properties['cACertificate']
foreach ($l in $life.Lines) { Write-Output ('Sign of life: ' + $l) }
if ($life.Stop) { Exit-Result 1 ('Result: not fixed - the server of {0} is gone, but that does not prove that the CA is: {1}. Nothing was changed.' -f $CAName, $life.Stop) }
Write-Output ('Before: {0} is registered on {1}, which no longer exists (proven above)' -f $CAName, $caHost)
# This object goes last: the removal scripts of the CA's AIA, CDP, KRA and NTAuth entries prove retirement from the host
# name held here, and once it is gone the health check no longer names those entries as leftovers of a retired CA. Refused while any remains.
$left = New-Object System.Collections.ArrayList
foreach ($c in @('AIA', 'KRA')) { if ([ADSI]::Exists((Get-AdsPath ('{0},CN={1},{2}' -f $rdn, $c, $pks)))) { [void]$left.Add(('its {0} object' -f $c)) } }
$cdpSearch = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath ('CN=CDP,' + $pks))), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f (ConvertTo-FilterValue $cn)))
$cdpLeft = @($cdpSearch.FindAll())
if ($cdpLeft.Count -gt 0) { [void]$left.Add(('{0} CDP object(s)' -f $cdpLeft.Count)) }
$inNtAuth = @(([ADSI](Get-AdsPath ('CN=NTAuthCertificates,' + $pks))).Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })
$ntThumbs = @($inNtAuth | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $_)).Thumbprint })
$inNt = @(Get-CaCertificateList $o.Properties['cACertificate'] $inNtAuth | Where-Object { $ntThumbs -contains $_ })
if ($inNt.Count -gt 0) { [void]$left.Add(('{0} certificate(s) in NTAuthCertificates' -f $inNt.Count)) }
if ($left.Count -gt 0) { Exit-Result 1 ('Result: not fixed - {0} still has {1}: remove those first (their removal scripts prove retirement from the host name in this object), then run this script last. Nothing was changed.' -f $CAName, ($left -join ', ')) }
# What the undo gives back, and what no undo can: named here, before anything is changed.
$records = New-Object System.Collections.ArrayList
[void]$records.Add((Get-UndoRecord $o $parent $rdn))
$odd = @($records | ForEach-Object { $_.Odd })
if ($odd.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the undo could not give back {0}: they are of a kind the undo cannot write back. Nothing was changed.' -f ($odd -join ', ')) }
foreach ($r in $records) {
    Write-Output ('Undo restores: {0}: {1} value(s) of {2} attribute(s), and its {3}' -f $r.Dn, [int](@($r.Values | ForEach-Object { @($_.Values).Count }) | Measure-Object -Sum).Sum, @($r.Values).Count, $(if ($r.Sections -match 'Audit') { 'owner, group, access list and audit list' } else { 'owner, group and access list' }))
    foreach ($k in $r.Lost.Keys) { Write-Output ('Undo cannot restore: {0} of {1} ({2})' -f $k, $r.Dn, $r.Lost[$k]) }
}
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$safe = $cn -replace '[\\/:*?"<>|]', '_'
$lines = foreach ($n in @($o.Properties.PropertyNames | Sort-Object)) { foreach ($v in @($o.Properties[$n])) { if ($v -is [byte[]]) { '{0}: <{1} bytes>' -f $n, $v.Length } else { '{0}: {1}' -f $n, [string]$v } } }
@('distinguishedName: ' + $dn) + $lines | Out-File (Join-Path $BackupPath ('{0}-{1}.txt' -f $Kind, $safe))
$data = Join-Path $BackupPath ('{0}-{1}-undo.xml' -f $Kind, $safe)
$records | Select-Object Dn, Path, ParentPath, Rdn, Class, Values, Sddl, Masks, Sections | Export-Clixml -LiteralPath $data -Depth 5
$check = @(Import-Clixml -LiteralPath $data)
if ($check.Count -ne $records.Count -or @($check | Where-Object { -not $_.Sddl }).Count -gt 0) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0} (every value and the security descriptor, in {1})' -f $BackupPath, (Split-Path -Leaf $data))
$undo = "Undo: foreach (`$r in @(Import-Clixml -LiteralPath '{0}')) {{ if ([adsi]::Exists(`$r.Path)) {{ continue }}; `$n = ([adsi]`$r.ParentPath).Create(`$r.Class, `$r.Rdn); foreach (`$a in @(`$r.Values)) {{ foreach (`$v in @(`$a.Values)) {{ [void]`$n.Properties[`$a.Name].Add(`$v) }} }}; `$n.CommitChanges(); `$n.psbase.Options.SecurityMasks = `$r.Masks; `$n.psbase.ObjectSecurity.SetSecurityDescriptorSddlForm(`$r.Sddl, `$r.Sections); `$n.CommitChanges() }}" -f ($data -replace "'", "''")
# 3. Change.
$changed = $true
$o.DeleteTree()
# 4. Verify.
if ([ADSI]::Exists((Get-AdsPath $dn))) { Exit-Result 2 ('Result: stopped partway - the object is still there. The state before the change is in {0}.' -f $BackupPath) }
Write-Output 'After: the object is gone'
Exit-Result 0 'Result: fixed - the Enrollment Services object of the retired CA is removed.'
```

### RP-38: Remove a leftover AIA object of a retired CA (`Remove-RetiredCaAiaObject.ps1`)
- Offered by the product: yes ("Copy fix script", after you type the name of the CA), only on a finding whose run confirmed the cause it repairs (`ca-host-retired`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-host-retired`; class Removal
- Applies to:        `STALE_REFERENCE`, category `StaleRef`, topic `CA_LEFTOVER_AIA`.
- Where to run:      On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Remove the Enrollment Services object of the CA last: its host name is what the proof of retirement is made for.
- Rights needed:     Enterprise Admin (the object is in the Configuration partition).
- Why it happens:    Uninstalling a CA removes only its Enrollment Services object; the AIA object stays (on purpose: clients still need the CA certificate for the certificates it issued) until someone removes it.
- Why the fix works: Once no certificate of the CA can be valid, nothing needs its CA certificate in AD; removing the object ends the leftover.
- Safety:            It acts only when the host that the CA's Enrollment Services object names is proven gone (the DNS servers of its own domain have no such name and the directory has no computer account for it), and refuses while a CA certificate of the CA has not expired unless you confirm with -NoValidCertificateLeft that no certificate it issued is still valid. It writes every value of the object to files first. It finds the CA by the name in the finding (its display name or its directory name) and escapes the name in every directory path (RFC 4514). Before it changes anything it names what no undo can give back.
- Parameters:        `-CAName` (required): The CA's name (the AIA object's name), from the finding. · `-NoValidCertificateLeft` (optional): Switch: you confirm that no certificate this CA issued is still valid (needed while its CA certificate has not expired). · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-38-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the export of the object (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when the object is gone; a second run says "Result: nothing to do". Then run the health check: the leftover AIA finding is gone.
- How to undo:       Run the line the script printed after "Undo:": it re-creates the object from the backup with every value it held and its owner, group and access list (and its audit list when the account that ran the script could read it). No undo can give back what the directory sets itself for a new object: its GUID and its creation and change stamps; the script names them before it changes anything. A tool that remembered the object by its GUID must look it up again.
- Risk:              Low: it refuses while a CA certificate of the CA is valid unless you confirm that no certificate it issued is still valid (before that, clients could fail to build their chains).
- Restart impact:    None: nothing restarts; clients read the directory again at their next refresh.
- Proven in lab (FIX-5): inject 2026-12-26 · detect 2026-12-26 (both accounts, Confirmed with the cause) · fix 2026-12-26 · verify 2026-12-26 · undo 2026-12-26 (test objects of one invented CA only (its Enterprise CA, AIA and KRA objects, two CRL containers as after a move, one NTAuth value): both accounts saw the cause confirmed while its newest CRL was overdue, and no cause while it was current; refused (exit 1, nothing changed) while the newest CRL was current, and when it was signed after the day given for the loss of the server; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo gave everything back (all five containers hash-equal); fixed again (exit 0); in the end the five containers were hash-equal to before)
- Earlier sessions:
  - Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Warning STALE_REFERENCE, Confirmed, cause ca-host-retired, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (ghost-CA cycle with test objects only (a CA name with a comma and a plus sign, its host gone): both accounts Warning or Information STALE_REFERENCE, Confirmed with the cause, old and new build; refused with exit code 1, nothing changed and no backup while the host was pointed at a live computer; fixed (exit 0), the leftover gone in the health check; the printed undo line run (exit 0), every object hash-equal to the injected state (values, owner, access list, audit list); fixed again (exit 0); a second run said nothing to do (exit 0); test objects removed, the Public Key Services subtree hash-equal to before (147 objects); final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
  - Proven in lab (FIX-15): inject 2026-12-09 · detect 2026-12-09 (Warning (AIA object) `STALE_REFERENCE`, cause `ca-host-retired` confirmed by the proof that the host is gone (its own domain's DNS server and the global catalog), administrator and normal user, on test objects of a CA that never existed, its name holding a comma and a plus sign) · fix 2026-12-09 · verify 2026-12-09 · undo 2026-12-09 (the printed undo line re-created the object from the backup: every value, the owner (a non-default one), the explicit access entry and the audit list equal to before (object state hash equal; only the GUID and the directory's own stamps differ, which the script named before the change), the fault back and detected again (Confirmed, ca-host-retired), then the script again; a second run said nothing to do; refused: the ghost host pointed at a live host (not proven; nothing changed); the test objects removed afterwards, the Public Key Services subtree equal to before)
  - Proven in lab (FIX-12): inject 2026-12-08 · detect 2026-12-08 (Information (AIA object) `STALE_REFERENCE`, cause `ca-host-retired` confirmed by the proof that the host is gone (its own domain's DNS server and the global catalog), administrator and normal user, on test objects of a CA that never existed) · fix 2026-12-08 · verify 2026-12-08 · undo 2026-12-08 (the printed undo line re-created the object with every value (equal to the original bytes), the fault back and detected again (Confirmed, ca-host-retired, both accounts), then the script again; a second run said nothing to do; refused: the live sub CA pointed at by hand (not proven; nothing changed), and a valid CA certificate without -NoValidCertificateLeft; the test objects removed afterwards, the Public Key Services subtree equal to before)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line re-created the object with every value, the fault back and detected again (Confirmed, ca-host-retired), then the script again; a second run said nothing to do; refused: a valid CA certificate without -NoValidCertificateLeft, and the live sub CA pointed at by hand, also while this computer could not resolve it (not proven; nothing changed))
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Information `STALE_REFERENCE`, topic `CA_LEFTOVER_AIA` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (certutil -dspublish of the exported certificate, then the script again; it refused without -NoValidCertificateLeft while the CA certificate was valid)

```powershell
<#
Fix: the AIA object of a retired CA (its host no longer exists) is still in Active Directory (fix script RP-38).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the object is in the Configuration partition).
Example: .\Remove-RetiredCaAiaObject.ps1 -CAName Example-Old-CA

Why the fault happens: uninstalling a CA removes only its Enrollment Services object; the AIA object stays (on purpose: clients still
need it for the certificates the CA issued) until someone removes it.
Why the fix works: once no certificate of the CA can be valid, nothing needs its CA certificate any more; removing the object ends the
leftover and its findings.
Safety: it acts only when the host that the CA's Enrollment Services object names is proven gone (the DNS servers of its own domain
have no such name and the directory has no computer account for it; "this computer cannot resolve or reach it" is never enough), and
refuses while a CA certificate of the CA has not expired unless you confirm with -NoValidCertificateLeft that no certificate it issued
is still valid. It writes every value of the object to files first. Remove the Enrollment Services object last (its host name is the
proof).
What it proves: that the server is gone, and that the directory shows no sign of life of the CA itself. A CA can be moved to another server
with its name and its key, and then it is alive. So the script reads when the CRLs of this CA in the directory were signed, and which CA
certificates it signed. It stops when one was signed after the day you give with -ServerGoneSince, when a current CRL stands under a
server that is not proven gone, and while the newest CRL is not overdue (unless you confirm with -LastCrlConfirmed that the CA was not
moved). It does not see a CRL that is published only on a web server: the health check reads those.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every value, and the printed undo line gives the objects back).
Undo: the script prints the exact command at the end ("Undo: ..."): it re-creates the object from the backup with every value and its
owner, group and access list (and its audit list when this account could read it). Before it changes anything, the script names what no
undo can give back (the GUID and the creation and change stamps that the directory sets itself).
#>
[CmdletBinding()]
param(
    # The CA's name (the object's name), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # Switch: you confirm that no certificate this CA issued is still valid (needed while its CA certificate has not expired).
    [switch]$NoValidCertificateLeft,
    # Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.
    [Nullable[datetime]]$ServerGoneSince,
    # Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is
    # not overdue).
    [switch]$LastCrlConfirmed,
    # Folder for the export of the object (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-38-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
# Proof of retirement: the same two facts the health check reads, never "this computer cannot resolve or reach
# it". 1. The DNS servers of the host's own domain (its domain controllers, at most three), asked directly, each one that answers says
# the name does not exist (DNS error 9003, the same in every display language), and at least one answers. 2. The global catalog holds
# no computer account with that DNS host name or HOST/ name, and the same search finds a domain controller's own account (an account
# that cannot see computer accounts proves nothing by finding none).
function Get-RetirementProof([string]$HostName) {
    $lines = New-Object System.Collections.ArrayList
    $h = ([string]$HostName).Trim().TrimEnd('.').ToLowerInvariant()
    $no = { param($why) [void]$lines.Add($why); return [pscustomobject]@{ Proven = $false; Lines = @($lines) } }
    if ($h -notmatch '^[a-z0-9-]+(\.[a-z0-9-]+)+$') { return (& $no ('"{0}" is not a DNS host name' -f $HostName)) }
    $dom = $h.Substring($h.IndexOf('.') + 1)
    $forest = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest()
    $d = @($forest.Domains | Where-Object { $_.Name -ieq $dom })
    if ($d.Count -eq 0) { return (& $no ('{0} is not a domain of this forest, so its DNS servers are not known' -f $dom)) }
    # A domain whose controllers cannot be listed, or that lists none, proves nothing (and must not stop the script with an error).
    $dcs = @()
    try { $dcs = @($d[0].DomainControllers | Select-Object -First 3 | ForEach-Object { [string]$_.Name } | Where-Object { $_ }) } catch { return (& $no ('the domain controllers of {0} could not be listed ({1})' -f $dom, $_.Exception.Message)) }
    if ($dcs.Count -eq 0) { return (& $no ('the domain {0} lists no domain controller, so its DNS servers cannot be asked' -f $dom)) }
    $nx = 0; $exists = 0
    foreach ($dc in $dcs) {
        try {
            $r = @(Resolve-DnsName -Name $h -Type A -Server $dc -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop)
            $exists++; [void]$lines.Add(('DNS server {0}: the name exists' -f $dc))
        }
        catch {
            if ($_.Exception.NativeErrorCode -eq 9003) { $nx++; [void]$lines.Add(('DNS server {0}: no such name' -f $dc)) }
            else { [void]$lines.Add(('DNS server {0}: no usable answer ({1})' -f $dc, $_.Exception.Message)) }
        }
    }
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $h))
    $acc = @($s.FindAll())
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(dNSHostName={0}))' -f $dcs[0].ToLowerInvariant()))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} computer account(s) named {1}; the domain controller''s own account {2}' -f $acc.Count, $h, $(if ($seen -gt 0) { 'found (the search sees computer accounts)' } else { 'NOT found (the search proves nothing)' })))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $acc.Count -eq 0 -and $seen -gt 0)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
# A sign of life of the CA itself. The proof above is about the server only: a CA can move to another server with its name and its key,
# and then it is alive. Read here, from the directory: every CRL kept for this CA name, under every host container, and every CA
# certificate that names this CA as its issuer. A CRL counts by its name alone, without a check of its signature: a wrong one can only
# stop this script. A CRL that is published only on a web server is not seen here; the health check reads those addresses.
function Read-DerItem([byte[]]$B, [int]$At) {
    $len = [int]$B[$At + 1]; $s = $At + 2
    if ($len -ge 128) { $n = $len - 128; $len = 0; for ($i = 0; $i -lt $n; $i++) { $len = $len * 256 + $B[$s + $i] }; $s += $n }
    return [pscustomobject]@{ Tag = [int]$B[$At]; Start = $s; End = $s + $len }
}
function ConvertFrom-DerTime([byte[]]$B, $Item) {
    $t = [Text.Encoding]::ASCII.GetString($B, $Item.Start, $Item.End - $Item.Start)
    if ($Item.Tag -eq 0x17) { $t = $(if ([int]$t.Substring(0, 2) -lt 50) { '20' } else { '19' }) + $t }
    return [datetime]::ParseExact($t.Substring(0, 14), 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal')
}
# When a CRL was signed, and when the next one is due (its "next CRL publish" time, else the end of its validity).
function Get-CrlDate([byte[]]$Crl) {
    $tbs = Read-DerItem $Crl (Read-DerItem $Crl 0).Start
    $p = $tbs.Start; $times = @()
    while ($p -lt $tbs.End) { $x = Read-DerItem $Crl $p; if ($x.Tag -eq 0x17 -or $x.Tag -eq 0x18) { $times += (ConvertFrom-DerTime $Crl $x) } elseif ($times.Count -gt 0) { break }; $p = $x.End }
    if ($times.Count -eq 0) { return $null }
    $due = $(if ($times.Count -gt 1) { $times[1] } else { [datetime]::MaxValue })
    $from = [math]::Max(0, $Crl.Length - 8192)
    $i = [BitConverter]::ToString($Crl, $from).IndexOf('06-09-2B-06-01-04-01-82-37-15-04-04-')
    if ($i -ge 0) { $o = Read-DerItem $Crl ($from + $i / 3 + 11); $due = ConvertFrom-DerTime $Crl (Read-DerItem $Crl $o.Start) }
    return [pscustomobject]@{ Signed = $times[0]; Due = $due }
}
# The proof of Get-RetirementProof for a server of which only the short name is known (a CRL container is named that way): in every
# domain of the forest.
function Get-ShortNameProof([string]$ShortName) {
    $lines = New-Object System.Collections.ArrayList; $all = $true
    foreach ($dm in @([DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains)) {
        $pf = Get-RetirementProof ('{0}.{1}' -f $ShortName, $dm.Name)
        foreach ($l in $pf.Lines) { [void]$lines.Add($l) }
        if (-not $pf.Proven) { $all = $false }
    }
    # A container name is cut after 15 characters: then a longer name that begins with it would be the same server.
    if ($ShortName.Length -ge 15) {
        $sl = New-Object DirectoryServices.DirectorySearcher(([ADSI]('GC://' + [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name)), ('(&(objectCategory=computer)(dNSHostName={0}*))' -f ($ShortName -replace '[^A-Za-z0-9-]', '')))
        if (@($sl.FindAll()).Count -gt 0) { $all = $false; [void]$lines.Add(('Global catalog: a computer account begins with {0}' -f $ShortName)) }
    }
    return [pscustomobject]@{ Proven = $all; Lines = @($lines) }
}
# Returns { Stop (the reason to stop, or empty); Lines (what was read) }.
function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {
    $lines = New-Object System.Collections.ArrayList; $stop = { param($why) return [pscustomobject]@{ Stop = $why; Lines = @($lines) } }
    $now = [datetime]::UtcNow; $bad = ''; $q = $CaCn -replace '\\', '\5c' -replace '\*', '\2a' -replace '\(', '\28' -replace '\)', '\29'
    $sr = New-Object DirectoryServices.DirectorySearcher(([ADSI]('LDAP://CN=CDP,' + $pks)), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f $q))
    foreach ($n in 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') { [void]$sr.PropertiesToLoad.Add($n) }
    $seen = @(foreach ($x in @($sr.FindAll())) {
        $box = ([string]$x.Properties['distinguishedname'][0] -split '(?<!\\),')[1] -replace '^CN=', ''
        foreach ($a in 'certificaterevocationlist', 'deltarevocationlist') {
            foreach ($v in @($x.Properties[$a] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 100 })) {
                try { $k = Get-CrlDate $v; if ($null -eq $k) { $bad = ('a CRL of {0} under {1} holds no date, so nothing shows whether the CA still works' -f $CaCn, $box); continue }; [pscustomobject]@{ What = ('the CRL under {0}' -f $box); Box = $box; Signed = $k.Signed; Due = $k.Due } }
                catch { $bad = ('a CRL of {0} under {1} could not be read ({2}), so nothing shows whether the CA still works' -f $CaCn, $box, $_.Exception.Message) }
            }
        }
    })
    if ($bad) { return (& $stop $bad) }
    $subjects = @($CaCertificates | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$_)).Subject } | Select-Object -Unique)
    foreach ($o in @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)) {
        foreach ($v in @($o.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })) {
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$v)
            if ($subjects -ccontains $c.Issuer -and $c.Issuer -cne $c.Subject) { $seen += [pscustomobject]@{ What = ('the certificate of {0}' -f $c.Subject); Box = ''; Signed = $c.NotBefore.ToUniversalTime(); Due = [datetime]::MinValue } }
        }
    }
    if ($seen.Count -eq 0) { [void]$lines.Add(('the directory holds no CRL of {0} and no certificate that it signed' -f $CaCn)); return (& $stop '') }
    foreach ($s in $seen) { [void]$lines.Add(('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC{2}' -f $s.What, $s.Signed, $(if ($s.Due -gt [datetime]::MinValue) { '; the next one is due on {0:yyyy-MM-dd HH:mm} UTC' -f $s.Due } else { '' }))) }
    if ($null -ne $ServerGoneSince) {
        $late = @($seen | Where-Object { $_.Signed -gt ([datetime]$ServerGoneSince).ToUniversalTime() } | Sort-Object Signed -Descending)
        if ($late.Count -gt 0) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC, after the day you gave for the loss of its server: the CA works on another server' -f $late[0].What, $late[0].Signed)) }
    }
    $current = @($seen | Where-Object { $_.Due -gt $now.AddDays(-1) } | Sort-Object Signed -Descending)
    foreach ($s in @($current | Where-Object { $_.Box -and $_.Box -ine ($CaHost -split '\.')[0] })) {
        if (-not (Get-ShortNameProof $s.Box).Proven) { return (& $stop ('the CA publishes its CRL under {0} (signed on {1:yyyy-MM-dd HH:mm} UTC), and that server is not proven gone: the CA was moved there' -f $s.Box, $s.Signed)) }
    }
    if ($current.Count -gt 0 -and -not $LastCrlConfirmed) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC and the next one is only due on {2:yyyy-MM-dd HH:mm} UTC, so nothing shows yet that the CA stopped. Wait until that day has passed: a new CRL then means that the CA works on another server. Or run again with -LastCrlConfirmed when you know that the CA was not moved' -f $current[0].What, $current[0].Signed, $current[0].Due)) }
    return (& $stop '')
}
# CA names in directory paths (RFC 4514): a name is escaped before it goes into a path, so a CA whose name holds a
# comma, a plus sign or another special character is found under its own name, never under another one.
function ConvertTo-RdnValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Value.Length; $i++) {
        $ch = $Value[$i]
        if ('\,+"<>;='.IndexOf($ch) -ge 0 -or ($i -eq 0 -and ($ch -eq '#' -or $ch -eq ' ')) -or ($i -eq $Value.Length - 1 -and $ch -eq ' ')) { [void]$sb.Append('\') }
        [void]$sb.Append($ch)
    }
    return $sb.ToString()
}
# A value inside a directory search filter (RFC 4515).
function ConvertTo-FilterValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) { if ('\*()'.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat('\{0:x2}', [int]$ch) } else { [void]$sb.Append($ch) } }
    return $sb.ToString()
}
# A distinguished name as an ADSI path (ADSI also needs a slash escaped).
function Get-AdsPath([string]$Dn) { return 'LDAP://' + $Dn.Replace('/', '\/') }
# Everything the undo needs to give an object back: its place, class and name, every value it holds, and its
# security descriptor (owner, group and access list, and the audit list when this account can read it). What no undo can give back is
# named, with the reason, before anything is changed.
$DirectorySet = [ordered]@{
    objectGUID            = 'the directory gives every new object a new GUID'
    whenCreated           = 'the directory stamps the time an object is created'
    whenChanged           = 'the directory stamps the time an object is changed'
    uSNCreated            = 'the directory numbers every creation itself'
    uSNChanged            = 'the directory numbers every change itself'
    dSCorePropagationData = 'the directory stamps it when it propagates permissions'
}
# Given back by re-creating the object with the same class and name in the same place (instanceType: the directory sets the same value).
$SameByItself = @('distinguishedName', 'name', 'cn', 'objectClass', 'instanceType', 'nTSecurityDescriptor')
function Get-UndoRecord($Entry, [string]$ParentDn, [string]$Rdn) {
    $values = New-Object System.Collections.ArrayList; $lost = [ordered]@{}; $odd = New-Object System.Collections.ArrayList
    foreach ($n in @($Entry.Properties.PropertyNames | Sort-Object)) {
        if ($SameByItself -contains $n) { continue }
        if ($DirectorySet.Contains($n)) { $lost[$n] = $DirectorySet[$n]; continue }
        $vals = @($Entry.Properties[$n])
        if (@($vals | Where-Object { $_ -is [byte[]] -or $_ -is [string] -or $_ -is [int] -or $_ -is [bool] }).Count -ne $vals.Count) { [void]$odd.Add($n); continue }
        [void]$values.Add([pscustomobject]@{ Name = $n; Values = @($vals) })
    }
    $masks = 'Owner, Group, Dacl, Sacl'; $sections = 'Owner, Group, Access, Audit'; $sddl = ''
    try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('All') } catch { $sddl = '' }
    if (-not $sddl) {
        $masks = 'Owner, Group, Dacl'; $sections = 'Owner, Group, Access'
        try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('Owner, Group, Access') } catch { $sddl = '' }
        if (-not $sddl) { Exit-Result 1 ('Result: not fixed - the security descriptor of {0},{1} could not be read, so the undo could not give it back. Nothing was changed.' -f $Rdn, $ParentDn) }
        $lost['audit list (SACL)'] = 'this account could not read it (that needs the right to manage auditing and the security log)'
    }
    $dn = '{0},{1}' -f $Rdn, $ParentDn
    return [pscustomobject]@{ Dn = $dn; Path = (Get-AdsPath $dn); ParentPath = (Get-AdsPath $ParentDn); Rdn = $Rdn.Replace('/', '\/'); Class = [string]@($Entry.Properties['objectClass'])[-1]
        Values = @($values); Sddl = $sddl; Masks = $masks; Sections = $sections; Lost = $lost; Odd = @($odd) }
}
$Kind = 'AIA'
$parent = 'CN=AIA,{0}' -f $pks
# The CA's Enterprise CA object, found by the name in the finding: its display name or its directory name (AD CS stores a CA name that
# holds special characters in a sanitised form, so the two can differ). Its directory name names the CA's other objects.
$sr = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath ('CN=Enrollment Services,' + $pks))), ('(&(objectClass=pKIEnrollmentService)(|(cn={0})(displayName={0})))' -f (ConvertTo-FilterValue $CAName)))
$sr.SearchScope = 'OneLevel'
$hits = @($sr.FindAll())
if ($hits.Count -gt 1) { Exit-Result 1 ('Result: not fixed - {0} Enterprise CA objects answer to the name {1}: give the CA''s directory name (the name of its object). Nothing was changed.' -f $hits.Count, $CAName) }
$cn = $(if ($hits.Count -eq 1) { [string]$hits[0].Properties['cn'][0] } else { $CAName })
$rdn = 'CN=' + (ConvertTo-RdnValue $cn)
$dn = '{0},{1}' -f $rdn, $parent
# 1. Precheck (read-only).
if (-not [ADSI]::Exists((Get-AdsPath $dn))) { Exit-Result 0 ('Result: nothing to do - no AIA object {0}.' -f $dn) }
$o = [ADSI](Get-AdsPath $dn)
if ($hits.Count -eq 0) { Exit-Result 1 ('Result: not fixed - {0} has no Enrollment Services object, so this script cannot prove that its host is gone (it reads the host name there). Remove the Enrollment Services object last. Nothing was changed.' -f $CAName) }
$eo = $hits[0].GetDirectoryEntry(); $caHost = [string]$eo.Properties['dNSHostName'].Value; $esCerts = @($eo.Properties['cACertificate'])
$proof = Get-RetirementProof $caHost
foreach ($l in $proof.Lines) { Write-Output ('Proof: ' + $l) }
if (-not $proof.Proven) { Exit-Result 1 ('Result: not fixed - it is not proven that the host {0} of {1} is gone (see the lines "Proof:" above): a CA whose host only this computer cannot resolve or reach is not retired. Nothing was changed.' -f $caHost, $CAName) }
$life = Get-SignOfLife $cn $caHost $esCerts
foreach ($l in $life.Lines) { Write-Output ('Sign of life: ' + $l) }
if ($life.Stop) { Exit-Result 1 ('Result: not fixed - the server of {0} is gone, but that does not prove that the CA is: {1}. Nothing was changed.' -f $CAName, $life.Stop) }
Write-Output ('Before: {0} is registered on {1}, which no longer exists (proven above)' -f $CAName, $caHost)
$aiaPath = Get-AdsPath ('{0},CN=AIA,{1}' -f $rdn, $pks); if ([ADSI]::Exists($aiaPath)) { $aia = @(([ADSI]$aiaPath).Properties['cACertificate']) } else { $aia = @() }
$live = @(@($aia) + @($esCerts) | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (,[byte[]]$_) } | Where-Object { $_.NotAfter -gt (Get-Date) } | Sort-Object NotAfter -Descending)
if ($live.Count -gt 0 -and -not $NoValidCertificateLeft) { Exit-Result 1 ('Result: not fixed - a CA certificate of {0} is valid until {1:yyyy-MM-dd}, so certificates it issued may still be valid and need this entry. Run again with -NoValidCertificateLeft only when you know that no certificate it issued is still valid. Nothing was changed.' -f $CAName, $live[0].NotAfter) }
# What the undo gives back, and what no undo can: named here, before anything is changed.
$records = New-Object System.Collections.ArrayList
[void]$records.Add((Get-UndoRecord $o $parent $rdn))
$odd = @($records | ForEach-Object { $_.Odd })
if ($odd.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the undo could not give back {0}: they are of a kind the undo cannot write back. Nothing was changed.' -f ($odd -join ', ')) }
foreach ($r in $records) {
    Write-Output ('Undo restores: {0}: {1} value(s) of {2} attribute(s), and its {3}' -f $r.Dn, [int](@($r.Values | ForEach-Object { @($_.Values).Count }) | Measure-Object -Sum).Sum, @($r.Values).Count, $(if ($r.Sections -match 'Audit') { 'owner, group, access list and audit list' } else { 'owner, group and access list' }))
    foreach ($k in $r.Lost.Keys) { Write-Output ('Undo cannot restore: {0} of {1} ({2})' -f $k, $r.Dn, $r.Lost[$k]) }
}
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$safe = $cn -replace '[\\/:*?"<>|]', '_'
$lines = foreach ($n in @($o.Properties.PropertyNames | Sort-Object)) { foreach ($v in @($o.Properties[$n])) { if ($v -is [byte[]]) { '{0}: <{1} bytes>' -f $n, $v.Length } else { '{0}: {1}' -f $n, [string]$v } } }
@('distinguishedName: ' + $dn) + $lines | Out-File (Join-Path $BackupPath ('{0}-{1}.txt' -f $Kind, $safe))
$data = Join-Path $BackupPath ('{0}-{1}-undo.xml' -f $Kind, $safe)
$records | Select-Object Dn, Path, ParentPath, Rdn, Class, Values, Sddl, Masks, Sections | Export-Clixml -LiteralPath $data -Depth 5
$check = @(Import-Clixml -LiteralPath $data)
if ($check.Count -ne $records.Count -or @($check | Where-Object { -not $_.Sddl }).Count -gt 0) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0} (every value and the security descriptor, in {1})' -f $BackupPath, (Split-Path -Leaf $data))
$undo = "Undo: foreach (`$r in @(Import-Clixml -LiteralPath '{0}')) {{ if ([adsi]::Exists(`$r.Path)) {{ continue }}; `$n = ([adsi]`$r.ParentPath).Create(`$r.Class, `$r.Rdn); foreach (`$a in @(`$r.Values)) {{ foreach (`$v in @(`$a.Values)) {{ [void]`$n.Properties[`$a.Name].Add(`$v) }} }}; `$n.CommitChanges(); `$n.psbase.Options.SecurityMasks = `$r.Masks; `$n.psbase.ObjectSecurity.SetSecurityDescriptorSddlForm(`$r.Sddl, `$r.Sections); `$n.CommitChanges() }}" -f ($data -replace "'", "''")
# 3. Change.
$changed = $true
$o.DeleteTree()
# 4. Verify.
if ([ADSI]::Exists((Get-AdsPath $dn))) { Exit-Result 2 ('Result: stopped partway - the object is still there. The state before the change is in {0}.' -f $BackupPath) }
Write-Output 'After: the object is gone'
Exit-Result 0 'Result: fixed - the AIA object of the retired CA is removed.'
```

### RP-39: Remove a leftover CDP object of a retired CA (`Remove-RetiredCaCdpObject.ps1`)
- Offered by the product: yes ("Copy fix script", after you type the name of the CA), only on a finding whose run confirmed the cause it repairs (`ca-host-retired`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-host-retired`; class Removal
- Applies to:        `STALE_REFERENCE`, category `StaleRef`, topic `CA_LEFTOVER_CDP`.
- Where to run:      On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Remove the Enrollment Services object of the CA last: its host name is what the proof of retirement is made for.
- Rights needed:     Enterprise Admin (the object is in the Configuration partition).
- Why it happens:    Uninstalling a CA leaves its CDP objects (on purpose: clients still check revocation of the certificates it issued) until someone removes them.
- Why the fix works: Once no certificate of the CA can be valid, nobody reads its CRLs; removing every CDP object of the CA in that host container (and the container when it is empty) ends the leftover.
- Safety:            It acts only when the host that the CA's Enrollment Services object names is proven gone (the DNS servers of its own domain have no such name and the directory has no computer account for it) and the CDP container is that host's, and refuses while a CA certificate of the CA has not expired unless you confirm with -NoValidCertificateLeft. It takes every CDP object of the CA in that container: the one named after the CA and those of earlier CA keys ("CA(1)", "CA(2)" ...), and nothing whose name only starts with the CA's name; objects of the CA under another host container are named and left alone. It writes every value of each (base and delta CRL) to files first and removes the host container only when it is empty. It finds the CA by the name in the finding (its display name or its directory name) and escapes the name in every directory path (RFC 4514). Before it changes anything it names what no undo can give back.
- Parameters:        `-CAName` (required): The CA's name (the name of its CDP objects, without the key index), from the finding. · `-HostName` (required): The CDP host container the objects are in (the CA host's short name), from the finding. · `-NoValidCertificateLeft` (optional): Switch: you confirm that no certificate this CA issued is still valid (needed while its CA certificate has not expired). · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-39-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the export of the object (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when every CDP object of the CA in that container is gone; a second run says "Result: nothing to do". Then run the health check: the leftover CDP findings and the CRL findings of those objects are gone.
- How to undo:       Run the line the script printed after "Undo:": it re-creates the host container (when the script removed it) and every CDP object it removed from the backup, each with every value it held and its owner, group and access list (and its audit list when the account that ran the script could read it). No undo can give back what the directory sets itself for a new object: its GUID and its creation and change stamps; the script names them before it changes anything. A tool that remembered the object by its GUID must look it up again.
- Risk:              Low: it refuses while a CA certificate of the CA is valid unless you confirm that no certificate it issued is still valid (before that, revocation checks through LDAP could fail).
- Restart impact:    None: nothing restarts; clients read the directory again at their next refresh.
- Proven in lab (FIX-5): inject 2026-12-26 · detect 2026-12-26 (both accounts, Confirmed with the cause) · fix 2026-12-26 · verify 2026-12-26 · undo 2026-12-26 (test objects of one invented CA only (its Enterprise CA, AIA and KRA objects, two CRL containers as after a move, one NTAuth value): both accounts saw the cause confirmed while its newest CRL was overdue, and no cause while it was current; refused (exit 1, nothing changed) while the newest CRL was current, and while a current CRL stood under a server that exists; the container of the earlier server of a moved CA was taken as well; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo gave everything back (all five containers hash-equal); fixed again (exit 0); in the end the five containers were hash-equal to before)
- Earlier sessions:
  - Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Warning STALE_REFERENCE, Confirmed, cause ca-host-retired, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (ghost-CA cycle with test objects only (a CA name with a comma and a plus sign, its host gone): both accounts Warning or Information STALE_REFERENCE, Confirmed with the cause, old and new build; refused with exit code 1, nothing changed and no backup while the host was pointed at a live computer; fixed (exit 0), the leftover gone in the health check; the printed undo line run (exit 0), every object hash-equal to the injected state (values, owner, access list, audit list); fixed again (exit 0); a second run said nothing to do (exit 0); test objects removed, the Public Key Services subtree hash-equal to before (147 objects); final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
  - Proven in lab (NIGHT-2): inject 2026-12-09 · detect 2026-12-09 (Warning (CDP objects) `STALE_REFERENCE`, cause `ca-host-retired` confirmed by the proof that the host is gone (its own domain's DNS server and the global catalog), administrator and normal user, on test objects of a CA that never existed (its name holding a comma and a plus sign) with three CDP objects (key index 0, (1) and (2)) in its host container, a decoy whose name only starts with the CA name, and a CDP object under another host container) · fix 2026-12-09 · verify 2026-12-09 · undo 2026-12-09 (the printed undo line re-created every removed CDP object (and in the second phase the host container) from the backup: every value, the owner, the explicit access entry and the audit list of each equal to before (object state hashes equal; only the GUIDs and the directory's own stamps differ, which the script named before the change); with the decoy present the decoy and the container stayed; the object under the other host container was named and left alone, and its own offer refused (not the host's container; nothing changed); the fault back and detected again (Confirmed, ca-host-retired), then the script again and a verify run (the three leftovers gone); a second run said nothing to do; the test objects removed afterwards, the Public Key Services subtree equal to before)
  - Proven in lab (FIX-15): inject 2026-12-09 · detect 2026-12-09 (Warning (CDP object) `STALE_REFERENCE`, cause `ca-host-retired` confirmed by the proof that the host is gone (its own domain's DNS server and the global catalog), administrator and normal user, on test objects of a CA that never existed, its name holding a comma and a plus sign) · fix 2026-12-09 · verify 2026-12-09 · undo 2026-12-09 (the printed undo line re-created the host container and the object from the backup: every value, the owner, the explicit access entry and the audit list of each equal to before (object state hashes equal; only the GUIDs and the directory's own stamps differ, which the script named before the change), the fault back and detected again (Confirmed, ca-host-retired), then the script again; a second run said nothing to do; the test objects removed afterwards, the Public Key Services subtree equal to before)
  - Proven in lab (FIX-12): inject 2026-12-08 · detect 2026-12-08 (Information (CDP object) `STALE_REFERENCE`, cause `ca-host-retired` confirmed by the proof that the host is gone (its own domain's DNS server and the global catalog), administrator and normal user, on test objects of a CA that never existed) · fix 2026-12-08 · verify 2026-12-08 · undo 2026-12-08 (the printed undo line re-created the host container and the object with every value (equal to the original bytes), the fault back and detected again (Confirmed, ca-host-retired, both accounts), then the script again; a second run said nothing to do; refused: the live sub CA pointed at by hand (not proven; nothing changed), and a valid CA certificate without -NoValidCertificateLeft; the test objects removed afterwards, the Public Key Services subtree equal to before)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line re-created the host container and the object with every value, the fault back and detected again (Confirmed, ca-host-retired), then the script again; a second run said nothing to do; refused: a valid CA certificate without -NoValidCertificateLeft, and the live sub CA pointed at by hand, also while this computer could not resolve it (not proven; nothing changed))
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Information `STALE_REFERENCE`, topic `CA_LEFTOVER_CDP` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (certutil -dspublish of the exported CRL, then the script again; it refused without -NoValidCertificateLeft while the CA certificate was valid)

```powershell
<#
Fix: the CDP object of a retired CA (its host no longer exists) is still in Active Directory; nobody publishes a new CRL there
(fix script RP-39).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the object is in the Configuration partition).
Example: .\Remove-RetiredCaCdpObject.ps1 -CAName Example-Old-CA -HostName OLD-CA01

Why the fault happens: uninstalling a CA leaves its CDP objects (on purpose: clients still check revocation of the certificates it issued)
until someone removes them.
Why the fix works: once no certificate of the CA can be valid, nobody reads its CRLs; removing every CDP object of the CA in that host
container (and the container when it is empty) ends the leftover.
Safety: it acts only when the host that the CA's Enrollment Services object names is proven gone (the DNS servers of its own domain
have no such name and the directory has no computer account for it; "this computer cannot resolve or reach it" is never enough) and
the CDP container is that host's, or that of an earlier server of the CA that is proven gone in the same way; it refuses while a CA certificate of the CA has not expired unless you confirm with
-NoValidCertificateLeft that no certificate it issued is still valid. It takes every CDP object of the CA in that container: the one
named after the CA and those of earlier CA keys ("CA(1)", "CA(2)" ...); objects of the CA under another host container are named and
left alone. It writes every value of each object (base and delta CRL) to files first and removes the host container only when it is
empty. Remove the Enrollment Services object last (its host name is the proof).
What it proves: that the server is gone, and that the directory shows no sign of life of the CA itself. A CA can be moved to another server
with its name and its key, and then it is alive. So the script reads when the CRLs of this CA in the directory were signed, and which CA
certificates it signed. It stops when one was signed after the day you give with -ServerGoneSince, when a current CRL stands under a
server that is not proven gone, and while the newest CRL is not overdue (unless you confirm with -LastCrlConfirmed that the CA was not
moved). It does not see a CRL that is published only on a web server: the health check reads those.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every value, and the printed undo line gives the objects back).
Undo: the script prints the exact command at the end ("Undo: ..."): it re-creates the container when it was removed and every object
from the backup, each with every value and its owner, group and access list (and its audit list when this account could read it).
Before it changes anything, the script names what no undo can give back (the GUID and the creation and change stamps that the directory
sets itself).
#>
[CmdletBinding()]
param(
    # The CA's name (the name of its CDP objects, without the key index), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # The CDP host container the objects are in (the CA host's short name), from the finding.
    [Parameter(Mandatory = $true)][string]$HostName,
    # Switch: you confirm that no certificate this CA issued is still valid (needed while its CA certificate has not expired).
    [switch]$NoValidCertificateLeft,
    # Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.
    [Nullable[datetime]]$ServerGoneSince,
    # Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is
    # not overdue).
    [switch]$LastCrlConfirmed,
    # Folder for the export of the object (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-39-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
# Proof of retirement: the same two facts the health check reads, never "this computer cannot resolve or reach
# it". 1. The DNS servers of the host's own domain (its domain controllers, at most three), asked directly, each one that answers says
# the name does not exist (DNS error 9003, the same in every display language), and at least one answers. 2. The global catalog holds
# no computer account with that DNS host name or HOST/ name, and the same search finds a domain controller's own account (an account
# that cannot see computer accounts proves nothing by finding none).
function Get-RetirementProof([string]$HostName) {
    $lines = New-Object System.Collections.ArrayList
    $h = ([string]$HostName).Trim().TrimEnd('.').ToLowerInvariant()
    $no = { param($why) [void]$lines.Add($why); return [pscustomobject]@{ Proven = $false; Lines = @($lines) } }
    if ($h -notmatch '^[a-z0-9-]+(\.[a-z0-9-]+)+$') { return (& $no ('"{0}" is not a DNS host name' -f $HostName)) }
    $dom = $h.Substring($h.IndexOf('.') + 1)
    $forest = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest()
    $d = @($forest.Domains | Where-Object { $_.Name -ieq $dom })
    if ($d.Count -eq 0) { return (& $no ('{0} is not a domain of this forest, so its DNS servers are not known' -f $dom)) }
    # A domain whose controllers cannot be listed, or that lists none, proves nothing (and must not stop the script with an error).
    $dcs = @()
    try { $dcs = @($d[0].DomainControllers | Select-Object -First 3 | ForEach-Object { [string]$_.Name } | Where-Object { $_ }) } catch { return (& $no ('the domain controllers of {0} could not be listed ({1})' -f $dom, $_.Exception.Message)) }
    if ($dcs.Count -eq 0) { return (& $no ('the domain {0} lists no domain controller, so its DNS servers cannot be asked' -f $dom)) }
    $nx = 0; $exists = 0
    foreach ($dc in $dcs) {
        try {
            $r = @(Resolve-DnsName -Name $h -Type A -Server $dc -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop)
            $exists++; [void]$lines.Add(('DNS server {0}: the name exists' -f $dc))
        }
        catch {
            if ($_.Exception.NativeErrorCode -eq 9003) { $nx++; [void]$lines.Add(('DNS server {0}: no such name' -f $dc)) }
            else { [void]$lines.Add(('DNS server {0}: no usable answer ({1})' -f $dc, $_.Exception.Message)) }
        }
    }
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $h))
    $acc = @($s.FindAll())
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(dNSHostName={0}))' -f $dcs[0].ToLowerInvariant()))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} computer account(s) named {1}; the domain controller''s own account {2}' -f $acc.Count, $h, $(if ($seen -gt 0) { 'found (the search sees computer accounts)' } else { 'NOT found (the search proves nothing)' })))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $acc.Count -eq 0 -and $seen -gt 0)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
# A sign of life of the CA itself. The proof above is about the server only: a CA can move to another server with its name and its key,
# and then it is alive. Read here, from the directory: every CRL kept for this CA name, under every host container, and every CA
# certificate that names this CA as its issuer. A CRL counts by its name alone, without a check of its signature: a wrong one can only
# stop this script. A CRL that is published only on a web server is not seen here; the health check reads those addresses.
function Read-DerItem([byte[]]$B, [int]$At) {
    $len = [int]$B[$At + 1]; $s = $At + 2
    if ($len -ge 128) { $n = $len - 128; $len = 0; for ($i = 0; $i -lt $n; $i++) { $len = $len * 256 + $B[$s + $i] }; $s += $n }
    return [pscustomobject]@{ Tag = [int]$B[$At]; Start = $s; End = $s + $len }
}
function ConvertFrom-DerTime([byte[]]$B, $Item) {
    $t = [Text.Encoding]::ASCII.GetString($B, $Item.Start, $Item.End - $Item.Start)
    if ($Item.Tag -eq 0x17) { $t = $(if ([int]$t.Substring(0, 2) -lt 50) { '20' } else { '19' }) + $t }
    return [datetime]::ParseExact($t.Substring(0, 14), 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal')
}
# When a CRL was signed, and when the next one is due (its "next CRL publish" time, else the end of its validity).
function Get-CrlDate([byte[]]$Crl) {
    $tbs = Read-DerItem $Crl (Read-DerItem $Crl 0).Start
    $p = $tbs.Start; $times = @()
    while ($p -lt $tbs.End) { $x = Read-DerItem $Crl $p; if ($x.Tag -eq 0x17 -or $x.Tag -eq 0x18) { $times += (ConvertFrom-DerTime $Crl $x) } elseif ($times.Count -gt 0) { break }; $p = $x.End }
    if ($times.Count -eq 0) { return $null }
    $due = $(if ($times.Count -gt 1) { $times[1] } else { [datetime]::MaxValue })
    $from = [math]::Max(0, $Crl.Length - 8192)
    $i = [BitConverter]::ToString($Crl, $from).IndexOf('06-09-2B-06-01-04-01-82-37-15-04-04-')
    if ($i -ge 0) { $o = Read-DerItem $Crl ($from + $i / 3 + 11); $due = ConvertFrom-DerTime $Crl (Read-DerItem $Crl $o.Start) }
    return [pscustomobject]@{ Signed = $times[0]; Due = $due }
}
# The proof of Get-RetirementProof for a server of which only the short name is known (a CRL container is named that way): in every
# domain of the forest.
function Get-ShortNameProof([string]$ShortName) {
    $lines = New-Object System.Collections.ArrayList; $all = $true
    foreach ($dm in @([DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains)) {
        $pf = Get-RetirementProof ('{0}.{1}' -f $ShortName, $dm.Name)
        foreach ($l in $pf.Lines) { [void]$lines.Add($l) }
        if (-not $pf.Proven) { $all = $false }
    }
    # A container name is cut after 15 characters: then a longer name that begins with it would be the same server.
    if ($ShortName.Length -ge 15) {
        $sl = New-Object DirectoryServices.DirectorySearcher(([ADSI]('GC://' + [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name)), ('(&(objectCategory=computer)(dNSHostName={0}*))' -f ($ShortName -replace '[^A-Za-z0-9-]', '')))
        if (@($sl.FindAll()).Count -gt 0) { $all = $false; [void]$lines.Add(('Global catalog: a computer account begins with {0}' -f $ShortName)) }
    }
    return [pscustomobject]@{ Proven = $all; Lines = @($lines) }
}
# Returns { Stop (the reason to stop, or empty); Lines (what was read) }.
function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {
    $lines = New-Object System.Collections.ArrayList; $stop = { param($why) return [pscustomobject]@{ Stop = $why; Lines = @($lines) } }
    $now = [datetime]::UtcNow; $bad = ''; $q = $CaCn -replace '\\', '\5c' -replace '\*', '\2a' -replace '\(', '\28' -replace '\)', '\29'
    $sr = New-Object DirectoryServices.DirectorySearcher(([ADSI]('LDAP://CN=CDP,' + $pks)), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f $q))
    foreach ($n in 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') { [void]$sr.PropertiesToLoad.Add($n) }
    $seen = @(foreach ($x in @($sr.FindAll())) {
        $box = ([string]$x.Properties['distinguishedname'][0] -split '(?<!\\),')[1] -replace '^CN=', ''
        foreach ($a in 'certificaterevocationlist', 'deltarevocationlist') {
            foreach ($v in @($x.Properties[$a] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 100 })) {
                try { $k = Get-CrlDate $v; if ($null -eq $k) { $bad = ('a CRL of {0} under {1} holds no date, so nothing shows whether the CA still works' -f $CaCn, $box); continue }; [pscustomobject]@{ What = ('the CRL under {0}' -f $box); Box = $box; Signed = $k.Signed; Due = $k.Due } }
                catch { $bad = ('a CRL of {0} under {1} could not be read ({2}), so nothing shows whether the CA still works' -f $CaCn, $box, $_.Exception.Message) }
            }
        }
    })
    if ($bad) { return (& $stop $bad) }
    $subjects = @($CaCertificates | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$_)).Subject } | Select-Object -Unique)
    foreach ($o in @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)) {
        foreach ($v in @($o.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })) {
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$v)
            if ($subjects -ccontains $c.Issuer -and $c.Issuer -cne $c.Subject) { $seen += [pscustomobject]@{ What = ('the certificate of {0}' -f $c.Subject); Box = ''; Signed = $c.NotBefore.ToUniversalTime(); Due = [datetime]::MinValue } }
        }
    }
    if ($seen.Count -eq 0) { [void]$lines.Add(('the directory holds no CRL of {0} and no certificate that it signed' -f $CaCn)); return (& $stop '') }
    foreach ($s in $seen) { [void]$lines.Add(('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC{2}' -f $s.What, $s.Signed, $(if ($s.Due -gt [datetime]::MinValue) { '; the next one is due on {0:yyyy-MM-dd HH:mm} UTC' -f $s.Due } else { '' }))) }
    if ($null -ne $ServerGoneSince) {
        $late = @($seen | Where-Object { $_.Signed -gt ([datetime]$ServerGoneSince).ToUniversalTime() } | Sort-Object Signed -Descending)
        if ($late.Count -gt 0) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC, after the day you gave for the loss of its server: the CA works on another server' -f $late[0].What, $late[0].Signed)) }
    }
    $current = @($seen | Where-Object { $_.Due -gt $now.AddDays(-1) } | Sort-Object Signed -Descending)
    foreach ($s in @($current | Where-Object { $_.Box -and $_.Box -ine ($CaHost -split '\.')[0] })) {
        if (-not (Get-ShortNameProof $s.Box).Proven) { return (& $stop ('the CA publishes its CRL under {0} (signed on {1:yyyy-MM-dd HH:mm} UTC), and that server is not proven gone: the CA was moved there' -f $s.Box, $s.Signed)) }
    }
    if ($current.Count -gt 0 -and -not $LastCrlConfirmed) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC and the next one is only due on {2:yyyy-MM-dd HH:mm} UTC, so nothing shows yet that the CA stopped. Wait until that day has passed: a new CRL then means that the CA works on another server. Or run again with -LastCrlConfirmed when you know that the CA was not moved' -f $current[0].What, $current[0].Signed, $current[0].Due)) }
    return (& $stop '')
}
# CA names in directory paths (RFC 4514): a name is escaped before it goes into a path, so a CA whose name holds a
# comma, a plus sign or another special character is found under its own name, never under another one.
function ConvertTo-RdnValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Value.Length; $i++) {
        $ch = $Value[$i]
        if ('\,+"<>;='.IndexOf($ch) -ge 0 -or ($i -eq 0 -and ($ch -eq '#' -or $ch -eq ' ')) -or ($i -eq $Value.Length - 1 -and $ch -eq ' ')) { [void]$sb.Append('\') }
        [void]$sb.Append($ch)
    }
    return $sb.ToString()
}
# A value inside a directory search filter (RFC 4515).
function ConvertTo-FilterValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) { if ('\*()'.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat('\{0:x2}', [int]$ch) } else { [void]$sb.Append($ch) } }
    return $sb.ToString()
}
# A distinguished name as an ADSI path (ADSI also needs a slash escaped).
function Get-AdsPath([string]$Dn) { return 'LDAP://' + $Dn.Replace('/', '\/') }
# Everything the undo needs to give an object back: its place, class and name, every value it holds, and its
# security descriptor (owner, group and access list, and the audit list when this account can read it). What no undo can give back is
# named, with the reason, before anything is changed.
$DirectorySet = [ordered]@{
    objectGUID            = 'the directory gives every new object a new GUID'
    whenCreated           = 'the directory stamps the time an object is created'
    whenChanged           = 'the directory stamps the time an object is changed'
    uSNCreated            = 'the directory numbers every creation itself'
    uSNChanged            = 'the directory numbers every change itself'
    dSCorePropagationData = 'the directory stamps it when it propagates permissions'
}
# Given back by re-creating the object with the same class and name in the same place (instanceType: the directory sets the same value).
$SameByItself = @('distinguishedName', 'name', 'cn', 'objectClass', 'instanceType', 'nTSecurityDescriptor')
function Get-UndoRecord($Entry, [string]$ParentDn, [string]$Rdn) {
    $values = New-Object System.Collections.ArrayList; $lost = [ordered]@{}; $odd = New-Object System.Collections.ArrayList
    foreach ($n in @($Entry.Properties.PropertyNames | Sort-Object)) {
        if ($SameByItself -contains $n) { continue }
        if ($DirectorySet.Contains($n)) { $lost[$n] = $DirectorySet[$n]; continue }
        $vals = @($Entry.Properties[$n])
        if (@($vals | Where-Object { $_ -is [byte[]] -or $_ -is [string] -or $_ -is [int] -or $_ -is [bool] }).Count -ne $vals.Count) { [void]$odd.Add($n); continue }
        [void]$values.Add([pscustomobject]@{ Name = $n; Values = @($vals) })
    }
    $masks = 'Owner, Group, Dacl, Sacl'; $sections = 'Owner, Group, Access, Audit'; $sddl = ''
    try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('All') } catch { $sddl = '' }
    if (-not $sddl) {
        $masks = 'Owner, Group, Dacl'; $sections = 'Owner, Group, Access'
        try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('Owner, Group, Access') } catch { $sddl = '' }
        if (-not $sddl) { Exit-Result 1 ('Result: not fixed - the security descriptor of {0},{1} could not be read, so the undo could not give it back. Nothing was changed.' -f $Rdn, $ParentDn) }
        $lost['audit list (SACL)'] = 'this account could not read it (that needs the right to manage auditing and the security log)'
    }
    $dn = '{0},{1}' -f $Rdn, $ParentDn
    return [pscustomobject]@{ Dn = $dn; Path = (Get-AdsPath $dn); ParentPath = (Get-AdsPath $ParentDn); Rdn = $Rdn.Replace('/', '\/'); Class = [string]@($Entry.Properties['objectClass'])[-1]
        Values = @($values); Sddl = $sddl; Masks = $masks; Sections = $sections; Lost = $lost; Odd = @($odd) }
}
$Kind = 'CDP'
# AD CS keeps one CDP object per CA key: the one named after the CA (key index 0) and, after each renewal with a new key, one named
# "CA(1)", "CA(2)" ... (the CRL name suffix). Every one of them belongs to the CA; a name that only starts with the CA's name does not.
function Test-CaCdpName([string]$Name, [string]$CaName) {
    if (-not $Name -or -not $CaName) { return $false }
    return ($Name -ieq $CaName -or $Name -imatch ('^' + [regex]::Escape($CaName) + '\(\d+\)$'))
}
$hostRdn = 'CN=' + (ConvertTo-RdnValue $HostName)
$parent = '{0},CN=CDP,{1}' -f $hostRdn, $pks
# The CA's Enterprise CA object, found by the name in the finding: its display name or its directory name (AD CS stores a CA name that
# holds special characters in a sanitised form, so the two can differ). Its directory name names the CA's other objects.
$sr = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath ('CN=Enrollment Services,' + $pks))), ('(&(objectClass=pKIEnrollmentService)(|(cn={0})(displayName={0})))' -f (ConvertTo-FilterValue $CAName)))
$sr.SearchScope = 'OneLevel'
$hits = @($sr.FindAll())
if ($hits.Count -gt 1) { Exit-Result 1 ('Result: not fixed - {0} Enterprise CA objects answer to the name {1}: give the CA''s directory name (the name of its object). Nothing was changed.' -f $hits.Count, $CAName) }
$cn = $(if ($hits.Count -eq 1) { [string]$hits[0].Properties['cn'][0] } else { $CAName })
$rdn = 'CN=' + (ConvertTo-RdnValue $cn)
# 1. Precheck (read-only).
# Every CDP object of the CA in the host container, in name order.
if (-not [ADSI]::Exists((Get-AdsPath $parent))) { Exit-Result 0 ('Result: nothing to do - no CDP host container {0}.' -f $parent) }
$hc = [ADSI](Get-AdsPath $parent)
$targets = @(@($hc.Children) | Where-Object { $_.psbase.SchemaClassName -eq 'cRLDistributionPoint' -and (Test-CaCdpName ([string]$_.Properties['cn'].Value) $cn) } | Sort-Object { [string]$_.Properties['cn'].Value })
if ($targets.Count -eq 0) { Exit-Result 0 ('Result: nothing to do - no CDP object of {0} under {1}.' -f $cn, $parent) }
# CDP objects of the same CA under another host container (an earlier host of the CA) are named and left alone: their host is not the one proven gone.
$sx = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath ('CN=CDP,' + $pks))), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*)))' -f (ConvertTo-FilterValue $cn)))
$hcDn = [string]$hc.Properties['distinguishedName'].Value
foreach ($x in @($sx.FindAll())) {
    $xdn = [string]$x.Properties['distinguishedName'][0]
    if ((Test-CaCdpName ([string]$x.Properties['cn'][0]) $cn) -and -not $xdn.EndsWith(',' + $hcDn, [StringComparison]::OrdinalIgnoreCase)) { Write-Output ('Not touched (another host container): {0}' -f $xdn) }
}
if ($hits.Count -eq 0) { Exit-Result 1 ('Result: not fixed - {0} has no Enrollment Services object, so this script cannot prove that its host is gone (it reads the host name there). Remove the Enrollment Services object last. Nothing was changed.' -f $CAName) }
$eo = $hits[0].GetDirectoryEntry(); $caHost = [string]$eo.Properties['dNSHostName'].Value; $esCerts = @($eo.Properties['cACertificate'])
$proof = Get-RetirementProof $caHost
foreach ($l in $proof.Lines) { Write-Output ('Proof: ' + $l) }
if (-not $proof.Proven) { Exit-Result 1 ('Result: not fixed - it is not proven that the host {0} of {1} is gone (see the lines "Proof:" above): a CA whose host only this computer cannot resolve or reach is not retired. Nothing was changed.' -f $caHost, $CAName) }
$life = Get-SignOfLife $cn $caHost $esCerts
foreach ($l in $life.Lines) { Write-Output ('Sign of life: ' + $l) }
if ($life.Stop) { Exit-Result 1 ('Result: not fixed - the server of {0} is gone, but that does not prove that the CA is: {1}. Nothing was changed.' -f $CAName, $life.Stop) }
Write-Output ('Before: {0} is registered on {1}, which no longer exists (proven above)' -f $CAName, $caHost)
# The container of another server than the one the CA names now: an earlier server of a CA that was moved. It must be proven gone as well.
if ($HostName -ine ($caHost -split '\.')[0]) {
    $old = Get-ShortNameProof $HostName
    foreach ($l in $old.Lines) { Write-Output ('Proof ({0}): {1}' -f $HostName, $l) }
    if (-not $old.Proven) { Exit-Result 1 ('Result: not fixed - the CDP container {0} is not the container of the host {1} that {2} is registered on, and it is not proven that the server {0} is gone (see the lines "Proof" above). Nothing was changed.' -f $HostName, $caHost, $CAName) }
    Write-Output ('Before: {0} is the container of an earlier server of {1}, which no longer exists either (proven above)' -f $HostName, $CAName)
}
$aiaPath = Get-AdsPath ('{0},CN=AIA,{1}' -f $rdn, $pks); if ([ADSI]::Exists($aiaPath)) { $aia = @(([ADSI]$aiaPath).Properties['cACertificate']) } else { $aia = @() }
$live = @(@($aia) + @($esCerts) | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (,[byte[]]$_) } | Where-Object { $_.NotAfter -gt (Get-Date) } | Sort-Object NotAfter -Descending)
if ($live.Count -gt 0 -and -not $NoValidCertificateLeft) { Exit-Result 1 ('Result: not fixed - a CA certificate of {0} is valid until {1:yyyy-MM-dd}, so certificates it issued may still be valid and need these entries. Run again with -NoValidCertificateLeft only when you know that no certificate it issued is still valid. Nothing was changed.' -f $CAName, $live[0].NotAfter) }
Write-Output ('Before: {0} CDP object(s) of {1} under {2}: {3}' -f $targets.Count, $cn, $HostName, (@($targets | ForEach-Object { [string]$_.Properties['cn'].Value }) -join ', '))
# What the undo gives back, and what no undo can: named here, before anything is changed. The host container is kept
# for the undo (and removed) only when every child of it is one of the CA's CDP objects.
$records = New-Object System.Collections.ArrayList
if (@($hc.Children).Count -eq $targets.Count) { [void]$records.Add((Get-UndoRecord $hc ('CN=CDP,' + $pks) $hostRdn)) }
foreach ($t in $targets) { [void]$records.Add((Get-UndoRecord $t $parent ('CN=' + (ConvertTo-RdnValue ([string]$t.Properties['cn'].Value))))) }
$odd = @($records | ForEach-Object { $_.Odd })
if ($odd.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the undo could not give back {0}: they are of a kind the undo cannot write back. Nothing was changed.' -f ($odd -join ', ')) }
foreach ($r in $records) {
    Write-Output ('Undo restores: {0}: {1} value(s) of {2} attribute(s), and its {3}' -f $r.Dn, [int](@($r.Values | ForEach-Object { @($_.Values).Count }) | Measure-Object -Sum).Sum, @($r.Values).Count, $(if ($r.Sections -match 'Audit') { 'owner, group, access list and audit list' } else { 'owner, group and access list' }))
    foreach ($k in $r.Lost.Keys) { Write-Output ('Undo cannot restore: {0} of {1} ({2})' -f $k, $r.Dn, $r.Lost[$k]) }
}
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$safe = $cn -replace '[\\/:*?"<>|]', '_'
foreach ($t in $targets) {
    $tn = [string]$t.Properties['cn'].Value
    $lines = foreach ($n in @($t.Properties.PropertyNames | Sort-Object)) { foreach ($v in @($t.Properties[$n])) { if ($v -is [byte[]]) { '{0}: <{1} bytes>' -f $n, $v.Length } else { '{0}: {1}' -f $n, [string]$v } } }
    @('distinguishedName: ' + [string]$t.Properties['distinguishedName'].Value) + $lines | Out-File (Join-Path $BackupPath ('{0}-{1}.txt' -f $Kind, ($tn -replace '[\\/:*?"<>|]', '_')))
}
$data = Join-Path $BackupPath ('{0}-{1}-undo.xml' -f $Kind, $safe)
$records | Select-Object Dn, Path, ParentPath, Rdn, Class, Values, Sddl, Masks, Sections | Export-Clixml -LiteralPath $data -Depth 5
$check = @(Import-Clixml -LiteralPath $data)
if ($check.Count -ne $records.Count -or @($check | Where-Object { -not $_.Sddl }).Count -gt 0) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0} (every value and the security descriptor of {1} object(s), in {2})' -f $BackupPath, $records.Count, (Split-Path -Leaf $data))
$undo = "Undo: foreach (`$r in @(Import-Clixml -LiteralPath '{0}')) {{ if ([adsi]::Exists(`$r.Path)) {{ continue }}; `$n = ([adsi]`$r.ParentPath).Create(`$r.Class, `$r.Rdn); foreach (`$a in @(`$r.Values)) {{ foreach (`$v in @(`$a.Values)) {{ [void]`$n.Properties[`$a.Name].Add(`$v) }} }}; `$n.CommitChanges(); `$n.psbase.Options.SecurityMasks = `$r.Masks; `$n.psbase.ObjectSecurity.SetSecurityDescriptorSddlForm(`$r.Sddl, `$r.Sections); `$n.CommitChanges() }}" -f ($data -replace "'", "''")
# 3. Change: every CDP object of the CA, then the host container when it is empty.
$changed = $true
$gonePaths = @($targets | ForEach-Object { [string]$_.psbase.Path })
foreach ($t in $targets) { $t.DeleteTree() }
$p = [ADSI](Get-AdsPath $parent); if (@($p.Children).Count -eq 0) { $p.DeleteTree(); Write-Output ('Removed the empty container {0}' -f $HostName) }
# 4. Verify: every one is gone.
if (@($gonePaths | Where-Object { [ADSI]::Exists($_) }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - a CDP object of the CA is still there. The state before the change is in {0}.' -f $BackupPath) }
Write-Output ('After: {0} CDP object(s) gone' -f $gonePaths.Count)
Exit-Result 0 'Result: fixed - every CDP object of the retired CA in that host container is removed.'
```

### RP-40: Remove a leftover KRA object of a retired CA (`Remove-RetiredCaKraObject.ps1`)
- Offered by the product: yes ("Copy fix script", after you type the name of the CA), only on a finding whose run confirmed the cause it repairs (`ca-host-retired`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-host-retired`; class Removal
- Applies to:        `STALE_REFERENCE`, category `StaleRef`, topic `CA_LEFTOVER_KRA`.
- Where to run:      On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Remove the Enrollment Services object of the CA last: its host name is what the proof of retirement is made for.
- Rights needed:     Enterprise Admin (the object is in the Configuration partition).
- Why it happens:    Uninstalling a CA does not remove its KRA object.
- Why the fix works: Without a CA there is nothing to recover keys from; keys the CA archived stay in its database or backup, not in this object. Removing it ends the leftover.
- Safety:            It acts only when the host that the CA's Enrollment Services object names is proven gone (the DNS servers of its own domain have no such name and the directory has no computer account for it). It writes every value of the object to files first. It finds the CA by the name in the finding (its display name or its directory name) and escapes the name in every directory path (RFC 4514). Before it changes anything it names what no undo can give back.
- Parameters:        `-CAName` (required): The CA's name (the KRA object's name), from the finding. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-40-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the export of the object (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when the object is gone; a second run says "Result: nothing to do". Then run the health check: the leftover KRA finding is gone.
- How to undo:       Run the line the script printed after "Undo:": it re-creates the object from the backup with every value it held and its owner, group and access list (and its audit list when the account that ran the script could read it). No undo can give back what the directory sets itself for a new object: its GUID and its creation and change stamps; the script names them before it changes anything. A tool that remembered the object by its GUID must look it up again.
- Risk:              Low: a retired CA cannot use it.
- Restart impact:    None: nothing restarts; clients read the directory again at their next refresh.
- Proven in lab (FIX-5): inject 2026-12-26 · detect 2026-12-26 (both accounts, Confirmed with the cause) · fix 2026-12-26 · verify 2026-12-26 · undo 2026-12-26 (test objects of one invented CA only (its Enterprise CA, AIA and KRA objects, two CRL containers as after a move, one NTAuth value): both accounts saw the cause confirmed while its newest CRL was overdue, and no cause while it was current; refused (exit 1, nothing changed) while the newest CRL was current; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo gave everything back (all five containers hash-equal); fixed again (exit 0); in the end the five containers were hash-equal to before)
- Earlier sessions:
  - Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Information STALE_REFERENCE, Confirmed, cause ca-host-retired, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (ghost-CA cycle with test objects only (a CA name with a comma and a plus sign, its host gone): both accounts Warning or Information STALE_REFERENCE, Confirmed with the cause, old and new build; refused with exit code 1, nothing changed and no backup while the host was pointed at a live computer; fixed (exit 0), the leftover gone in the health check; the printed undo line run (exit 0), every object hash-equal to the injected state (values, owner, access list, audit list); fixed again (exit 0); a second run said nothing to do (exit 0); test objects removed, the Public Key Services subtree hash-equal to before (147 objects); final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
  - Proven in lab (FIX-15): inject 2026-12-09 · detect 2026-12-09 (Information (KRA object) `STALE_REFERENCE`, cause `ca-host-retired` confirmed by the proof that the host is gone (its own domain's DNS server and the global catalog), administrator and normal user, on test objects of a CA that never existed, its name holding a comma and a plus sign) · fix 2026-12-09 · verify 2026-12-09 · undo 2026-12-09 (the printed undo line re-created the object from the backup: every value, the owner, the explicit access entry and the audit list equal to before (object state hash equal; only the GUID and the directory's own stamps differ, which the script named before the change), the fault back and detected again (Confirmed, ca-host-retired), then the script again; a second run said nothing to do; refused: the ghost host pointed at a live host (not proven; nothing changed); the test objects removed afterwards, the Public Key Services subtree equal to before)
  - Proven in lab (FIX-12): inject 2026-12-08 · detect 2026-12-08 (Information (KRA object) `STALE_REFERENCE`, cause `ca-host-retired` confirmed by the proof that the host is gone (its own domain's DNS server and the global catalog), administrator and normal user, on test objects of a CA that never existed) · fix 2026-12-08 · verify 2026-12-08 · undo 2026-12-08 (the printed undo line re-created the object with every value, the fault back and detected again (Confirmed, ca-host-retired, both accounts), then the script again; a second run said nothing to do; refused: the live sub CA pointed at by hand (not proven; nothing changed); the test objects removed afterwards, the Public Key Services subtree equal to before)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line re-created the object with every value, the fault back and detected again (Confirmed, ca-host-retired), then the script again; a second run said nothing to do; refused the live sub CA pointed at by hand, also while this computer could not resolve it (not proven; nothing changed))
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Information `STALE_REFERENCE`, topic `CA_LEFTOVER_KRA` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (the object re-created from the export (ADSI), then the script again)

```powershell
<#
Fix: the KRA object of a retired CA (its host no longer exists) is still in Active Directory (fix script RP-40).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the object is in the Configuration partition).
Example: .\Remove-RetiredCaKraObject.ps1 -CAName Example-Old-CA

Why the fault happens: uninstalling a CA does not remove its KRA object.
Why the fix works: without a CA there is nothing to recover keys from; keys the CA archived stay in its database or backup, not in this
object. Removing it ends the leftover.
Safety: it acts only when the host that the CA's Enrollment Services object names is proven gone (the DNS servers of its own domain
have no such name and the directory has no computer account for it; "this computer cannot resolve or reach it" is never enough). It
writes every value of the object to files first. Remove the Enrollment Services object last (its host name is the proof).
What it proves: that the server is gone, and that the directory shows no sign of life of the CA itself. A CA can be moved to another server
with its name and its key, and then it is alive. So the script reads when the CRLs of this CA in the directory were signed, and which CA
certificates it signed. It stops when one was signed after the day you give with -ServerGoneSince, when a current CRL stands under a
server that is not proven gone, and while the newest CRL is not overdue (unless you confirm with -LastCrlConfirmed that the CA was not
moved). It does not see a CRL that is published only on a web server: the health check reads those.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every value, and the printed undo line gives the objects back).
Undo: the script prints the exact command at the end ("Undo: ..."): it re-creates the object from the backup with every value and its
owner, group and access list (and its audit list when this account could read it). Before it changes anything, the script names what no
undo can give back (the GUID and the creation and change stamps that the directory sets itself).
#>
[CmdletBinding()]
param(
    # The CA's name (the object's name), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.
    [Nullable[datetime]]$ServerGoneSince,
    # Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is
    # not overdue).
    [switch]$LastCrlConfirmed,
    # Folder for the export of the object (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-40-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
# Proof of retirement: the same two facts the health check reads, never "this computer cannot resolve or reach
# it". 1. The DNS servers of the host's own domain (its domain controllers, at most three), asked directly, each one that answers says
# the name does not exist (DNS error 9003, the same in every display language), and at least one answers. 2. The global catalog holds
# no computer account with that DNS host name or HOST/ name, and the same search finds a domain controller's own account (an account
# that cannot see computer accounts proves nothing by finding none).
function Get-RetirementProof([string]$HostName) {
    $lines = New-Object System.Collections.ArrayList
    $h = ([string]$HostName).Trim().TrimEnd('.').ToLowerInvariant()
    $no = { param($why) [void]$lines.Add($why); return [pscustomobject]@{ Proven = $false; Lines = @($lines) } }
    if ($h -notmatch '^[a-z0-9-]+(\.[a-z0-9-]+)+$') { return (& $no ('"{0}" is not a DNS host name' -f $HostName)) }
    $dom = $h.Substring($h.IndexOf('.') + 1)
    $forest = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest()
    $d = @($forest.Domains | Where-Object { $_.Name -ieq $dom })
    if ($d.Count -eq 0) { return (& $no ('{0} is not a domain of this forest, so its DNS servers are not known' -f $dom)) }
    # A domain whose controllers cannot be listed, or that lists none, proves nothing (and must not stop the script with an error).
    $dcs = @()
    try { $dcs = @($d[0].DomainControllers | Select-Object -First 3 | ForEach-Object { [string]$_.Name } | Where-Object { $_ }) } catch { return (& $no ('the domain controllers of {0} could not be listed ({1})' -f $dom, $_.Exception.Message)) }
    if ($dcs.Count -eq 0) { return (& $no ('the domain {0} lists no domain controller, so its DNS servers cannot be asked' -f $dom)) }
    $nx = 0; $exists = 0
    foreach ($dc in $dcs) {
        try {
            $r = @(Resolve-DnsName -Name $h -Type A -Server $dc -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop)
            $exists++; [void]$lines.Add(('DNS server {0}: the name exists' -f $dc))
        }
        catch {
            if ($_.Exception.NativeErrorCode -eq 9003) { $nx++; [void]$lines.Add(('DNS server {0}: no such name' -f $dc)) }
            else { [void]$lines.Add(('DNS server {0}: no usable answer ({1})' -f $dc, $_.Exception.Message)) }
        }
    }
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $h))
    $acc = @($s.FindAll())
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(dNSHostName={0}))' -f $dcs[0].ToLowerInvariant()))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} computer account(s) named {1}; the domain controller''s own account {2}' -f $acc.Count, $h, $(if ($seen -gt 0) { 'found (the search sees computer accounts)' } else { 'NOT found (the search proves nothing)' })))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $acc.Count -eq 0 -and $seen -gt 0)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
# A sign of life of the CA itself. The proof above is about the server only: a CA can move to another server with its name and its key,
# and then it is alive. Read here, from the directory: every CRL kept for this CA name, under every host container, and every CA
# certificate that names this CA as its issuer. A CRL counts by its name alone, without a check of its signature: a wrong one can only
# stop this script. A CRL that is published only on a web server is not seen here; the health check reads those addresses.
function Read-DerItem([byte[]]$B, [int]$At) {
    $len = [int]$B[$At + 1]; $s = $At + 2
    if ($len -ge 128) { $n = $len - 128; $len = 0; for ($i = 0; $i -lt $n; $i++) { $len = $len * 256 + $B[$s + $i] }; $s += $n }
    return [pscustomobject]@{ Tag = [int]$B[$At]; Start = $s; End = $s + $len }
}
function ConvertFrom-DerTime([byte[]]$B, $Item) {
    $t = [Text.Encoding]::ASCII.GetString($B, $Item.Start, $Item.End - $Item.Start)
    if ($Item.Tag -eq 0x17) { $t = $(if ([int]$t.Substring(0, 2) -lt 50) { '20' } else { '19' }) + $t }
    return [datetime]::ParseExact($t.Substring(0, 14), 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal')
}
# When a CRL was signed, and when the next one is due (its "next CRL publish" time, else the end of its validity).
function Get-CrlDate([byte[]]$Crl) {
    $tbs = Read-DerItem $Crl (Read-DerItem $Crl 0).Start
    $p = $tbs.Start; $times = @()
    while ($p -lt $tbs.End) { $x = Read-DerItem $Crl $p; if ($x.Tag -eq 0x17 -or $x.Tag -eq 0x18) { $times += (ConvertFrom-DerTime $Crl $x) } elseif ($times.Count -gt 0) { break }; $p = $x.End }
    if ($times.Count -eq 0) { return $null }
    $due = $(if ($times.Count -gt 1) { $times[1] } else { [datetime]::MaxValue })
    $from = [math]::Max(0, $Crl.Length - 8192)
    $i = [BitConverter]::ToString($Crl, $from).IndexOf('06-09-2B-06-01-04-01-82-37-15-04-04-')
    if ($i -ge 0) { $o = Read-DerItem $Crl ($from + $i / 3 + 11); $due = ConvertFrom-DerTime $Crl (Read-DerItem $Crl $o.Start) }
    return [pscustomobject]@{ Signed = $times[0]; Due = $due }
}
# The proof of Get-RetirementProof for a server of which only the short name is known (a CRL container is named that way): in every
# domain of the forest.
function Get-ShortNameProof([string]$ShortName) {
    $lines = New-Object System.Collections.ArrayList; $all = $true
    foreach ($dm in @([DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains)) {
        $pf = Get-RetirementProof ('{0}.{1}' -f $ShortName, $dm.Name)
        foreach ($l in $pf.Lines) { [void]$lines.Add($l) }
        if (-not $pf.Proven) { $all = $false }
    }
    # A container name is cut after 15 characters: then a longer name that begins with it would be the same server.
    if ($ShortName.Length -ge 15) {
        $sl = New-Object DirectoryServices.DirectorySearcher(([ADSI]('GC://' + [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name)), ('(&(objectCategory=computer)(dNSHostName={0}*))' -f ($ShortName -replace '[^A-Za-z0-9-]', '')))
        if (@($sl.FindAll()).Count -gt 0) { $all = $false; [void]$lines.Add(('Global catalog: a computer account begins with {0}' -f $ShortName)) }
    }
    return [pscustomobject]@{ Proven = $all; Lines = @($lines) }
}
# Returns { Stop (the reason to stop, or empty); Lines (what was read) }.
function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {
    $lines = New-Object System.Collections.ArrayList; $stop = { param($why) return [pscustomobject]@{ Stop = $why; Lines = @($lines) } }
    $now = [datetime]::UtcNow; $bad = ''; $q = $CaCn -replace '\\', '\5c' -replace '\*', '\2a' -replace '\(', '\28' -replace '\)', '\29'
    $sr = New-Object DirectoryServices.DirectorySearcher(([ADSI]('LDAP://CN=CDP,' + $pks)), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f $q))
    foreach ($n in 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') { [void]$sr.PropertiesToLoad.Add($n) }
    $seen = @(foreach ($x in @($sr.FindAll())) {
        $box = ([string]$x.Properties['distinguishedname'][0] -split '(?<!\\),')[1] -replace '^CN=', ''
        foreach ($a in 'certificaterevocationlist', 'deltarevocationlist') {
            foreach ($v in @($x.Properties[$a] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 100 })) {
                try { $k = Get-CrlDate $v; if ($null -eq $k) { $bad = ('a CRL of {0} under {1} holds no date, so nothing shows whether the CA still works' -f $CaCn, $box); continue }; [pscustomobject]@{ What = ('the CRL under {0}' -f $box); Box = $box; Signed = $k.Signed; Due = $k.Due } }
                catch { $bad = ('a CRL of {0} under {1} could not be read ({2}), so nothing shows whether the CA still works' -f $CaCn, $box, $_.Exception.Message) }
            }
        }
    })
    if ($bad) { return (& $stop $bad) }
    $subjects = @($CaCertificates | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$_)).Subject } | Select-Object -Unique)
    foreach ($o in @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)) {
        foreach ($v in @($o.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })) {
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$v)
            if ($subjects -ccontains $c.Issuer -and $c.Issuer -cne $c.Subject) { $seen += [pscustomobject]@{ What = ('the certificate of {0}' -f $c.Subject); Box = ''; Signed = $c.NotBefore.ToUniversalTime(); Due = [datetime]::MinValue } }
        }
    }
    if ($seen.Count -eq 0) { [void]$lines.Add(('the directory holds no CRL of {0} and no certificate that it signed' -f $CaCn)); return (& $stop '') }
    foreach ($s in $seen) { [void]$lines.Add(('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC{2}' -f $s.What, $s.Signed, $(if ($s.Due -gt [datetime]::MinValue) { '; the next one is due on {0:yyyy-MM-dd HH:mm} UTC' -f $s.Due } else { '' }))) }
    if ($null -ne $ServerGoneSince) {
        $late = @($seen | Where-Object { $_.Signed -gt ([datetime]$ServerGoneSince).ToUniversalTime() } | Sort-Object Signed -Descending)
        if ($late.Count -gt 0) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC, after the day you gave for the loss of its server: the CA works on another server' -f $late[0].What, $late[0].Signed)) }
    }
    $current = @($seen | Where-Object { $_.Due -gt $now.AddDays(-1) } | Sort-Object Signed -Descending)
    foreach ($s in @($current | Where-Object { $_.Box -and $_.Box -ine ($CaHost -split '\.')[0] })) {
        if (-not (Get-ShortNameProof $s.Box).Proven) { return (& $stop ('the CA publishes its CRL under {0} (signed on {1:yyyy-MM-dd HH:mm} UTC), and that server is not proven gone: the CA was moved there' -f $s.Box, $s.Signed)) }
    }
    if ($current.Count -gt 0 -and -not $LastCrlConfirmed) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC and the next one is only due on {2:yyyy-MM-dd HH:mm} UTC, so nothing shows yet that the CA stopped. Wait until that day has passed: a new CRL then means that the CA works on another server. Or run again with -LastCrlConfirmed when you know that the CA was not moved' -f $current[0].What, $current[0].Signed, $current[0].Due)) }
    return (& $stop '')
}
# CA names in directory paths (RFC 4514): a name is escaped before it goes into a path, so a CA whose name holds a
# comma, a plus sign or another special character is found under its own name, never under another one.
function ConvertTo-RdnValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Value.Length; $i++) {
        $ch = $Value[$i]
        if ('\,+"<>;='.IndexOf($ch) -ge 0 -or ($i -eq 0 -and ($ch -eq '#' -or $ch -eq ' ')) -or ($i -eq $Value.Length - 1 -and $ch -eq ' ')) { [void]$sb.Append('\') }
        [void]$sb.Append($ch)
    }
    return $sb.ToString()
}
# A value inside a directory search filter (RFC 4515).
function ConvertTo-FilterValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) { if ('\*()'.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat('\{0:x2}', [int]$ch) } else { [void]$sb.Append($ch) } }
    return $sb.ToString()
}
# A distinguished name as an ADSI path (ADSI also needs a slash escaped).
function Get-AdsPath([string]$Dn) { return 'LDAP://' + $Dn.Replace('/', '\/') }
# Everything the undo needs to give an object back: its place, class and name, every value it holds, and its
# security descriptor (owner, group and access list, and the audit list when this account can read it). What no undo can give back is
# named, with the reason, before anything is changed.
$DirectorySet = [ordered]@{
    objectGUID            = 'the directory gives every new object a new GUID'
    whenCreated           = 'the directory stamps the time an object is created'
    whenChanged           = 'the directory stamps the time an object is changed'
    uSNCreated            = 'the directory numbers every creation itself'
    uSNChanged            = 'the directory numbers every change itself'
    dSCorePropagationData = 'the directory stamps it when it propagates permissions'
}
# Given back by re-creating the object with the same class and name in the same place (instanceType: the directory sets the same value).
$SameByItself = @('distinguishedName', 'name', 'cn', 'objectClass', 'instanceType', 'nTSecurityDescriptor')
function Get-UndoRecord($Entry, [string]$ParentDn, [string]$Rdn) {
    $values = New-Object System.Collections.ArrayList; $lost = [ordered]@{}; $odd = New-Object System.Collections.ArrayList
    foreach ($n in @($Entry.Properties.PropertyNames | Sort-Object)) {
        if ($SameByItself -contains $n) { continue }
        if ($DirectorySet.Contains($n)) { $lost[$n] = $DirectorySet[$n]; continue }
        $vals = @($Entry.Properties[$n])
        if (@($vals | Where-Object { $_ -is [byte[]] -or $_ -is [string] -or $_ -is [int] -or $_ -is [bool] }).Count -ne $vals.Count) { [void]$odd.Add($n); continue }
        [void]$values.Add([pscustomobject]@{ Name = $n; Values = @($vals) })
    }
    $masks = 'Owner, Group, Dacl, Sacl'; $sections = 'Owner, Group, Access, Audit'; $sddl = ''
    try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('All') } catch { $sddl = '' }
    if (-not $sddl) {
        $masks = 'Owner, Group, Dacl'; $sections = 'Owner, Group, Access'
        try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('Owner, Group, Access') } catch { $sddl = '' }
        if (-not $sddl) { Exit-Result 1 ('Result: not fixed - the security descriptor of {0},{1} could not be read, so the undo could not give it back. Nothing was changed.' -f $Rdn, $ParentDn) }
        $lost['audit list (SACL)'] = 'this account could not read it (that needs the right to manage auditing and the security log)'
    }
    $dn = '{0},{1}' -f $Rdn, $ParentDn
    return [pscustomobject]@{ Dn = $dn; Path = (Get-AdsPath $dn); ParentPath = (Get-AdsPath $ParentDn); Rdn = $Rdn.Replace('/', '\/'); Class = [string]@($Entry.Properties['objectClass'])[-1]
        Values = @($values); Sddl = $sddl; Masks = $masks; Sections = $sections; Lost = $lost; Odd = @($odd) }
}
$Kind = 'KRA'
$parent = 'CN=KRA,{0}' -f $pks
# The CA's Enterprise CA object, found by the name in the finding: its display name or its directory name (AD CS stores a CA name that
# holds special characters in a sanitised form, so the two can differ). Its directory name names the CA's other objects.
$sr = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath ('CN=Enrollment Services,' + $pks))), ('(&(objectClass=pKIEnrollmentService)(|(cn={0})(displayName={0})))' -f (ConvertTo-FilterValue $CAName)))
$sr.SearchScope = 'OneLevel'
$hits = @($sr.FindAll())
if ($hits.Count -gt 1) { Exit-Result 1 ('Result: not fixed - {0} Enterprise CA objects answer to the name {1}: give the CA''s directory name (the name of its object). Nothing was changed.' -f $hits.Count, $CAName) }
$cn = $(if ($hits.Count -eq 1) { [string]$hits[0].Properties['cn'][0] } else { $CAName })
$rdn = 'CN=' + (ConvertTo-RdnValue $cn)
$dn = '{0},{1}' -f $rdn, $parent
# 1. Precheck (read-only).
if (-not [ADSI]::Exists((Get-AdsPath $dn))) { Exit-Result 0 ('Result: nothing to do - no KRA object {0}.' -f $dn) }
$o = [ADSI](Get-AdsPath $dn)
if ($hits.Count -eq 0) { Exit-Result 1 ('Result: not fixed - {0} has no Enrollment Services object, so this script cannot prove that its host is gone (it reads the host name there). Remove the Enrollment Services object last. Nothing was changed.' -f $CAName) }
$eo = $hits[0].GetDirectoryEntry(); $caHost = [string]$eo.Properties['dNSHostName'].Value; $esCerts = @($eo.Properties['cACertificate'])
$proof = Get-RetirementProof $caHost
foreach ($l in $proof.Lines) { Write-Output ('Proof: ' + $l) }
if (-not $proof.Proven) { Exit-Result 1 ('Result: not fixed - it is not proven that the host {0} of {1} is gone (see the lines "Proof:" above): a CA whose host only this computer cannot resolve or reach is not retired. Nothing was changed.' -f $caHost, $CAName) }
$life = Get-SignOfLife $cn $caHost $esCerts
foreach ($l in $life.Lines) { Write-Output ('Sign of life: ' + $l) }
if ($life.Stop) { Exit-Result 1 ('Result: not fixed - the server of {0} is gone, but that does not prove that the CA is: {1}. Nothing was changed.' -f $CAName, $life.Stop) }
Write-Output ('Before: {0} is registered on {1}, which no longer exists (proven above)' -f $CAName, $caHost)
# What the undo gives back, and what no undo can: named here, before anything is changed.
$records = New-Object System.Collections.ArrayList
[void]$records.Add((Get-UndoRecord $o $parent $rdn))
$odd = @($records | ForEach-Object { $_.Odd })
if ($odd.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the undo could not give back {0}: they are of a kind the undo cannot write back. Nothing was changed.' -f ($odd -join ', ')) }
foreach ($r in $records) {
    Write-Output ('Undo restores: {0}: {1} value(s) of {2} attribute(s), and its {3}' -f $r.Dn, [int](@($r.Values | ForEach-Object { @($_.Values).Count }) | Measure-Object -Sum).Sum, @($r.Values).Count, $(if ($r.Sections -match 'Audit') { 'owner, group, access list and audit list' } else { 'owner, group and access list' }))
    foreach ($k in $r.Lost.Keys) { Write-Output ('Undo cannot restore: {0} of {1} ({2})' -f $k, $r.Dn, $r.Lost[$k]) }
}
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$safe = $cn -replace '[\\/:*?"<>|]', '_'
$lines = foreach ($n in @($o.Properties.PropertyNames | Sort-Object)) { foreach ($v in @($o.Properties[$n])) { if ($v -is [byte[]]) { '{0}: <{1} bytes>' -f $n, $v.Length } else { '{0}: {1}' -f $n, [string]$v } } }
@('distinguishedName: ' + $dn) + $lines | Out-File (Join-Path $BackupPath ('{0}-{1}.txt' -f $Kind, $safe))
$data = Join-Path $BackupPath ('{0}-{1}-undo.xml' -f $Kind, $safe)
$records | Select-Object Dn, Path, ParentPath, Rdn, Class, Values, Sddl, Masks, Sections | Export-Clixml -LiteralPath $data -Depth 5
$check = @(Import-Clixml -LiteralPath $data)
if ($check.Count -ne $records.Count -or @($check | Where-Object { -not $_.Sddl }).Count -gt 0) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0} (every value and the security descriptor, in {1})' -f $BackupPath, (Split-Path -Leaf $data))
$undo = "Undo: foreach (`$r in @(Import-Clixml -LiteralPath '{0}')) {{ if ([adsi]::Exists(`$r.Path)) {{ continue }}; `$n = ([adsi]`$r.ParentPath).Create(`$r.Class, `$r.Rdn); foreach (`$a in @(`$r.Values)) {{ foreach (`$v in @(`$a.Values)) {{ [void]`$n.Properties[`$a.Name].Add(`$v) }} }}; `$n.CommitChanges(); `$n.psbase.Options.SecurityMasks = `$r.Masks; `$n.psbase.ObjectSecurity.SetSecurityDescriptorSddlForm(`$r.Sddl, `$r.Sections); `$n.CommitChanges() }}" -f ($data -replace "'", "''")
# 3. Change.
$changed = $true
$o.DeleteTree()
# 4. Verify.
if ([ADSI]::Exists((Get-AdsPath $dn))) { Exit-Result 2 ('Result: stopped partway - the object is still there. The state before the change is in {0}.' -f $BackupPath) }
Write-Output 'After: the object is gone'
Exit-Result 0 'Result: fixed - the KRA object of the retired CA is removed.'
```

### RP-41: Remove a retired CA's certificate from NTAuth (`Remove-RetiredCaNtAuthCertificate.ps1`)
- Offered by the product: yes ("Copy fix script", after you type the name of the CA), only on a finding whose run confirmed the cause it repairs (`ca-host-retired`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-host-retired`; class Removal
- Applies to:        `STALE_REFERENCE`, category `StaleRef`, topic `CA_LEFTOVER_NTAUTH`.
- Where to run:      On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Move users to logon certificates from the CA that stays first, and run it before the CA's Enterprise CA object is removed (its host name is the proof).
- Rights needed:     Enterprise Admin (the object is in the Configuration partition).
- Why it happens:    The server of the CA was lost or wiped without uninstalling the CA, so nothing took its certificate out of NTAuth. (After a proper uninstall the certificate stays there too, but then nothing in the directory proves whose it is any more: follow the guided steps in that case.)
- Why the fix works: Domain controllers and clients read NTAuth from this object (clients copy it at their next autoenrolment refresh); without the value the retired CA is no longer trusted for smart card and certificate logon.
- Safety:            It removes only the one value with this thumbprint, and only when the certificate belongs to an Enterprise CA object of this forest and the host it names is proven gone (the DNS servers of its own domain and the directory). An earlier certificate of a renewed CA belongs to it when a later one names it or has the same name and key; any other certificate is refused, also that of a CA that was uninstalled properly. It refuses while the certificate is valid unless you confirm with -NoValidCertificateLeft, and while it is the only certificate on the list, and writes every NTAuth certificate to a file first. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-Thumbprint` (required): The thumbprint of the CA certificate to remove from NTAuth, from the finding. · `-NoValidCertificateLeft` (optional): A switch you must decide (VERIFY-1 V1-12): write $true only when you know that no certificate this CA issued is still valid; with $false the script refuses while the CA certificate has not expired, and nothing is changed. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-41-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the export of the NTAuth values (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     The script ends with "Result: fixed" only when the value is gone; a second run says "Result: nothing to do". Then run the health check: the leftover NTAuth finding is gone (a client's local NTAuth copy follows at its next autoenrolment refresh).
- How to undo:       Run the line the script printed after "Undo:": it adds the certificate to NTAuth again.
- Risk:              High: logon with certificates the CA issued stops working. It acts only when the CA's host is proven gone, and refuses while the certificate is valid unless you confirm that no certificate it issued is still valid.
- Restart impact:    None: nothing restarts; clients read the directory again at their next refresh.
- Proven in lab (FIX-5): inject 2026-12-26 · detect 2026-12-26 (both accounts, Confirmed with the cause) · fix 2026-12-26 · verify 2026-12-26 · undo 2026-12-26 (test objects of one invented CA only (its Enterprise CA, AIA and KRA objects, two CRL containers as after a move, one NTAuth value): both accounts saw the cause confirmed while its newest CRL was overdue, and no cause while it was current; refused (exit 1, nothing changed) while the newest CRL was current, when it was signed after the day given for the loss of the server, while a current CRL stood under a server that exists, and without the confirmation about valid certificates; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo gave everything back (all five containers hash-equal); fixed again (exit 0); in the end the five containers were hash-equal to before)
- Earlier sessions:
  - Proven in lab (LAB-7): inject 2026-12-23 · detect 2026-12-23 (both accounts, Confirmed with the cause) · fix 2026-12-23 · verify 2026-12-23 · undo 2026-12-23 (test values only: the entry of an invented CA in Enrollment Services and its certificate in NTAuth; both accounts saw the cause confirmed; refused with exit code 1 and nothing changed while the certificate was valid and -NoValidCertificateLeft was not given; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo line put the certificate back; fixed again (exit 0); both containers hash-equal to before, final runs of both accounts equal to the baseline; the earlier certificate of a renewed CA, a list with one certificate and a write the directory refuses were proven by tests, not live)
  - Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (on test objects of a nonexistent CA: the printed undo line put the certificate back into NTAuth, the fault back and detected again (Confirmed, ca-host-retired), then the script again; a second run said nothing to do; refused: the valid certificate without -NoValidCertificateLeft, and the live sub CA's certificate, also while this computer could not resolve it)
  - Proven in lab (BUILD-3): inject 2026-12-02 · detect 2026-12-02 (Warning `STALE_REFERENCE`, topic `CA_LEFTOVER_NTAUTH` (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (certutil -dspublish of the exported certificate, then the script again; it refused the certificate of a live CA)

```powershell
<#
Fix: NTAuth still trusts the CA certificate of a retired CA (its host no longer exists) for smart card and certificate logon
(fix script RP-41).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (NTAuth is in the Configuration partition).
Example: .\Remove-RetiredCaNtAuthCertificate.ps1 -Thumbprint 0123456789ABCDEF0123456789ABCDEF01234567

Why the fault happens: the server of the CA was lost or wiped without uninstalling the CA, so nothing took its certificate out of NTAuth.
Why the fix works: NTAuth is the list of CAs whose certificates domain controllers accept for logon; a retired CA does not belong there.
Safety: it acts only when an Enterprise CA object of this forest holds the certificate and the host it names is proven gone (the DNS
servers of its own domain have no such name and the directory has no computer account for it; "this computer cannot resolve or reach
it" is never enough). An earlier certificate of a CA that was renewed counts as its own when a later certificate of the CA names it, or
when it has the same name and the same key. Any other certificate is refused, also that of a CA that was uninstalled properly: that takes
the Enterprise CA object away, and with it the proof. It refuses while the certificate is valid unless you confirm with
-NoValidCertificateLeft, and while it is the only certificate on the list (the directory does not accept an empty list), and writes every
NTAuth certificate to a file first. Run it before the Enterprise CA object is removed (its host name is the proof).
What it proves: that the server is gone, and that the directory shows no sign of life of the CA itself. A CA can be moved to another server
with its name and its key, and then it is alive. So the script reads when the CRLs of this CA in the directory were signed, and which CA
certificates it signed. It stops when one was signed after the day you give with -ServerGoneSince, when a current CRL stands under a
server that is not proven gone, and while the newest CRL is not overdue (unless you confirm with -LastCrlConfirmed that the CA was not
moved). It does not see a CRL that is published only on a web server: the health check reads those.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it adds the certificate to NTAuth again.
#>
[CmdletBinding()]
param(
    # The thumbprint of the CA certificate to remove from NTAuth, from the finding.
    [Parameter(Mandatory = $true)][string]$Thumbprint,
    # Switch: you confirm that no certificate this CA issued is still valid (needed while the CA certificate has not expired).
    [switch]$NoValidCertificateLeft,
    # Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.
    [Nullable[datetime]]$ServerGoneSince,
    # Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is
    # not overdue).
    [switch]$LastCrlConfirmed,
    # Folder for the NTAuth export (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-41-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
# Proof of retirement: the same two facts the health check reads, never "this computer cannot resolve or reach
# it". 1. The DNS servers of the host's own domain (its domain controllers, at most three), asked directly, each one that answers says
# the name does not exist (DNS error 9003, the same in every display language), and at least one answers. 2. The global catalog holds
# no computer account with that DNS host name or HOST/ name, and the same search finds a domain controller's own account (an account
# that cannot see computer accounts proves nothing by finding none).
function Get-RetirementProof([string]$HostName) {
    $lines = New-Object System.Collections.ArrayList
    $h = ([string]$HostName).Trim().TrimEnd('.').ToLowerInvariant()
    $no = { param($why) [void]$lines.Add($why); return [pscustomobject]@{ Proven = $false; Lines = @($lines) } }
    if ($h -notmatch '^[a-z0-9-]+(\.[a-z0-9-]+)+$') { return (& $no ('"{0}" is not a DNS host name' -f $HostName)) }
    $dom = $h.Substring($h.IndexOf('.') + 1)
    $forest = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest()
    $d = @($forest.Domains | Where-Object { $_.Name -ieq $dom })
    if ($d.Count -eq 0) { return (& $no ('{0} is not a domain of this forest, so its DNS servers are not known' -f $dom)) }
    # A domain whose controllers cannot be listed, or that lists none, proves nothing (and must not stop the script with an error).
    $dcs = @()
    try { $dcs = @($d[0].DomainControllers | Select-Object -First 3 | ForEach-Object { [string]$_.Name } | Where-Object { $_ }) } catch { return (& $no ('the domain controllers of {0} could not be listed ({1})' -f $dom, $_.Exception.Message)) }
    if ($dcs.Count -eq 0) { return (& $no ('the domain {0} lists no domain controller, so its DNS servers cannot be asked' -f $dom)) }
    $nx = 0; $exists = 0
    foreach ($dc in $dcs) {
        try {
            $r = @(Resolve-DnsName -Name $h -Type A -Server $dc -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop)
            $exists++; [void]$lines.Add(('DNS server {0}: the name exists' -f $dc))
        }
        catch {
            if ($_.Exception.NativeErrorCode -eq 9003) { $nx++; [void]$lines.Add(('DNS server {0}: no such name' -f $dc)) }
            else { [void]$lines.Add(('DNS server {0}: no usable answer ({1})' -f $dc, $_.Exception.Message)) }
        }
    }
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $h))
    $acc = @($s.FindAll())
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(dNSHostName={0}))' -f $dcs[0].ToLowerInvariant()))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} computer account(s) named {1}; the domain controller''s own account {2}' -f $acc.Count, $h, $(if ($seen -gt 0) { 'found (the search sees computer accounts)' } else { 'NOT found (the search proves nothing)' })))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $acc.Count -eq 0 -and $seen -gt 0)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
# A sign of life of the CA itself. The proof above is about the server only: a CA can move to another server with its name and its key,
# and then it is alive. Read here, from the directory: every CRL kept for this CA name, under every host container, and every CA
# certificate that names this CA as its issuer. A CRL counts by its name alone, without a check of its signature: a wrong one can only
# stop this script. A CRL that is published only on a web server is not seen here; the health check reads those addresses.
function Read-DerItem([byte[]]$B, [int]$At) {
    $len = [int]$B[$At + 1]; $s = $At + 2
    if ($len -ge 128) { $n = $len - 128; $len = 0; for ($i = 0; $i -lt $n; $i++) { $len = $len * 256 + $B[$s + $i] }; $s += $n }
    return [pscustomobject]@{ Tag = [int]$B[$At]; Start = $s; End = $s + $len }
}
function ConvertFrom-DerTime([byte[]]$B, $Item) {
    $t = [Text.Encoding]::ASCII.GetString($B, $Item.Start, $Item.End - $Item.Start)
    if ($Item.Tag -eq 0x17) { $t = $(if ([int]$t.Substring(0, 2) -lt 50) { '20' } else { '19' }) + $t }
    return [datetime]::ParseExact($t.Substring(0, 14), 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal')
}
# When a CRL was signed, and when the next one is due (its "next CRL publish" time, else the end of its validity).
function Get-CrlDate([byte[]]$Crl) {
    $tbs = Read-DerItem $Crl (Read-DerItem $Crl 0).Start
    $p = $tbs.Start; $times = @()
    while ($p -lt $tbs.End) { $x = Read-DerItem $Crl $p; if ($x.Tag -eq 0x17 -or $x.Tag -eq 0x18) { $times += (ConvertFrom-DerTime $Crl $x) } elseif ($times.Count -gt 0) { break }; $p = $x.End }
    if ($times.Count -eq 0) { return $null }
    $due = $(if ($times.Count -gt 1) { $times[1] } else { [datetime]::MaxValue })
    $from = [math]::Max(0, $Crl.Length - 8192)
    $i = [BitConverter]::ToString($Crl, $from).IndexOf('06-09-2B-06-01-04-01-82-37-15-04-04-')
    if ($i -ge 0) { $o = Read-DerItem $Crl ($from + $i / 3 + 11); $due = ConvertFrom-DerTime $Crl (Read-DerItem $Crl $o.Start) }
    return [pscustomobject]@{ Signed = $times[0]; Due = $due }
}
# The proof of Get-RetirementProof for a server of which only the short name is known (a CRL container is named that way): in every
# domain of the forest.
function Get-ShortNameProof([string]$ShortName) {
    $lines = New-Object System.Collections.ArrayList; $all = $true
    foreach ($dm in @([DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains)) {
        $pf = Get-RetirementProof ('{0}.{1}' -f $ShortName, $dm.Name)
        foreach ($l in $pf.Lines) { [void]$lines.Add($l) }
        if (-not $pf.Proven) { $all = $false }
    }
    # A container name is cut after 15 characters: then a longer name that begins with it would be the same server.
    if ($ShortName.Length -ge 15) {
        $sl = New-Object DirectoryServices.DirectorySearcher(([ADSI]('GC://' + [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name)), ('(&(objectCategory=computer)(dNSHostName={0}*))' -f ($ShortName -replace '[^A-Za-z0-9-]', '')))
        if (@($sl.FindAll()).Count -gt 0) { $all = $false; [void]$lines.Add(('Global catalog: a computer account begins with {0}' -f $ShortName)) }
    }
    return [pscustomobject]@{ Proven = $all; Lines = @($lines) }
}
# Returns { Stop (the reason to stop, or empty); Lines (what was read) }.
function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {
    $lines = New-Object System.Collections.ArrayList; $stop = { param($why) return [pscustomobject]@{ Stop = $why; Lines = @($lines) } }
    $now = [datetime]::UtcNow; $bad = ''; $q = $CaCn -replace '\\', '\5c' -replace '\*', '\2a' -replace '\(', '\28' -replace '\)', '\29'
    $sr = New-Object DirectoryServices.DirectorySearcher(([ADSI]('LDAP://CN=CDP,' + $pks)), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f $q))
    foreach ($n in 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') { [void]$sr.PropertiesToLoad.Add($n) }
    $seen = @(foreach ($x in @($sr.FindAll())) {
        $box = ([string]$x.Properties['distinguishedname'][0] -split '(?<!\\),')[1] -replace '^CN=', ''
        foreach ($a in 'certificaterevocationlist', 'deltarevocationlist') {
            foreach ($v in @($x.Properties[$a] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 100 })) {
                try { $k = Get-CrlDate $v; if ($null -eq $k) { $bad = ('a CRL of {0} under {1} holds no date, so nothing shows whether the CA still works' -f $CaCn, $box); continue }; [pscustomobject]@{ What = ('the CRL under {0}' -f $box); Box = $box; Signed = $k.Signed; Due = $k.Due } }
                catch { $bad = ('a CRL of {0} under {1} could not be read ({2}), so nothing shows whether the CA still works' -f $CaCn, $box, $_.Exception.Message) }
            }
        }
    })
    if ($bad) { return (& $stop $bad) }
    $subjects = @($CaCertificates | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$_)).Subject } | Select-Object -Unique)
    foreach ($o in @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)) {
        foreach ($v in @($o.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })) {
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$v)
            if ($subjects -ccontains $c.Issuer -and $c.Issuer -cne $c.Subject) { $seen += [pscustomobject]@{ What = ('the certificate of {0}' -f $c.Subject); Box = ''; Signed = $c.NotBefore.ToUniversalTime(); Due = [datetime]::MinValue } }
        }
    }
    if ($seen.Count -eq 0) { [void]$lines.Add(('the directory holds no CRL of {0} and no certificate that it signed' -f $CaCn)); return (& $stop '') }
    foreach ($s in $seen) { [void]$lines.Add(('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC{2}' -f $s.What, $s.Signed, $(if ($s.Due -gt [datetime]::MinValue) { '; the next one is due on {0:yyyy-MM-dd HH:mm} UTC' -f $s.Due } else { '' }))) }
    if ($null -ne $ServerGoneSince) {
        $late = @($seen | Where-Object { $_.Signed -gt ([datetime]$ServerGoneSince).ToUniversalTime() } | Sort-Object Signed -Descending)
        if ($late.Count -gt 0) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC, after the day you gave for the loss of its server: the CA works on another server' -f $late[0].What, $late[0].Signed)) }
    }
    $current = @($seen | Where-Object { $_.Due -gt $now.AddDays(-1) } | Sort-Object Signed -Descending)
    foreach ($s in @($current | Where-Object { $_.Box -and $_.Box -ine ($CaHost -split '\.')[0] })) {
        if (-not (Get-ShortNameProof $s.Box).Proven) { return (& $stop ('the CA publishes its CRL under {0} (signed on {1:yyyy-MM-dd HH:mm} UTC), and that server is not proven gone: the CA was moved there' -f $s.Box, $s.Signed)) }
    }
    if ($current.Count -gt 0 -and -not $LastCrlConfirmed) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC and the next one is only due on {2:yyyy-MM-dd HH:mm} UTC, so nothing shows yet that the CA stopped. Wait until that day has passed: a new CRL then means that the CA works on another server. Or run again with -LastCrlConfirmed when you know that the CA was not moved' -f $current[0].What, $current[0].Signed, $current[0].Due)) }
    return (& $stop '')
}
# The certificates of one CA, by thumbprint: those in its Enterprise CA object, and each earlier one that a later one of them names itself
# (the extension "Previous CA certificate hash", 1.3.6.1.4.1.311.21.2, inside the signed certificate) or that has the same name and the
# same key. A name alone is never enough: any certificate can copy it.
function Get-CaCertificateList($Own, $Others) {
    $set = New-Object System.Collections.ArrayList; $rest = New-Object System.Collections.ArrayList
    foreach ($v in $Own) { if ($v -is [byte[]] -and $v.Length -gt 1) { [void]$set.Add((New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $v))) } }
    foreach ($v in $Others) { if ($v -is [byte[]] -and $v.Length -gt 1) { [void]$rest.Add((New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $v))) } }
    do {
        $more = @(foreach ($c in $rest) {
            if (@($set | Where-Object { $_.Thumbprint -eq $c.Thumbprint }).Count -gt 0) { continue }
            foreach ($k in $set) {
                $named = $k.Extensions['1.3.6.1.4.1.311.21.2']
                if (($null -ne $named -and ([BitConverter]::ToString($named.RawData) -replace '-', '') -eq ('0414' + $c.Thumbprint)) -or ($k.Subject -ceq $c.Subject -and $k.GetPublicKeyString() -eq $c.GetPublicKeyString())) { $c; break }
            }
        })
        foreach ($c in $more) { [void]$set.Add($c) }
    } while ($more.Count -gt 0)
    return @($set | ForEach-Object { $_.Thumbprint } | Select-Object -Unique)
}
function Get-Thumb([byte[]]$B) { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (,$B)).Thumbprint }
$want = ($Thumbprint -replace '[^0-9A-Fa-f]', '').ToUpperInvariant()
$nt = [ADSI]('LDAP://CN=NTAuthCertificates,{0}' -f $pks)
# 1. Precheck (read-only).
$vals = @($nt.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })
$match = @($vals | Where-Object { (Get-Thumb $_) -eq $want })
Write-Output ('Before: NTAuth holds {0} certificate(s); matching {1}' -f $vals.Count, $match.Count)
if ($match.Count -eq 0) { Exit-Result 0 'Result: nothing to do - the certificate is not in NTAuth (any more).' }
# The CA whose certificate this is must be an Enterprise CA of this forest whose host is proven gone. A certificate that belongs to no
# Enterprise CA object (a third-party or standalone CA put into NTAuth on purpose, a CA that was uninstalled) has no such proof: refused.
# The certificates between an earlier one and the current one are looked for in NTAuth and in the CA's AIA object.
$aia = @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)
$holders = @(foreach ($ca in @(([ADSI]('LDAP://CN=Enrollment Services,{0}' -f $pks)).Children)) {
    $name = [string]$ca.Properties['cn'].Value
    $others = New-Object System.Collections.ArrayList; foreach ($v in $vals) { [void]$others.Add($v) }
    foreach ($x in $aia) { if ([string]$x.Properties['cn'].Value -eq $name) { foreach ($v in $x.Properties['cACertificate']) { [void]$others.Add($v) } } }
    if ((Get-CaCertificateList $ca.Properties['cACertificate'] $others) -contains $want) { $ca }
})
if ($holders.Count -eq 0) { Exit-Result 1 ('Result: not fixed - the certificate {0} belongs to no Enterprise CA object of this forest, so nothing proves that its CA is retired (it may be a CA put into NTAuth on purpose, or a CA that was uninstalled properly). Nothing was changed.' -f $want) }
foreach ($hd in $holders) {
    $caName = [string]$hd.Properties['cn'].Value; $caHost = [string]$hd.Properties['dNSHostName'].Value
    $proof = Get-RetirementProof $caHost
    foreach ($l in $proof.Lines) { Write-Output ('Proof ({0}): {1}' -f $caName, $l) }
    if ((Get-CaCertificateList $hd.Properties['cACertificate'] @()) -notcontains $want) { Write-Output ('Proof ({0}): the certificate is an earlier certificate of this CA (a later one names it, or it has the same name and key)' -f $caName) }
    if (-not $proof.Proven) { Exit-Result 1 ('Result: not fixed - it is not proven that the host {0} of {1} is gone (see the lines "Proof:" above): a CA whose host only this computer cannot resolve or reach is not retired. Nothing was changed.' -f $caHost, $caName) }
    $life = Get-SignOfLife $caName $caHost $hd.Properties['cACertificate']
    foreach ($l in $life.Lines) { Write-Output ('Sign of life ({0}): {1}' -f $caName, $l) }
    if ($life.Stop) { Exit-Result 1 ('Result: not fixed - the server of {0} is gone, but that does not prove that the CA is: {1}. Nothing was changed.' -f $caName, $life.Stop) }
}
if (@($nt.Properties['cACertificate']).Count -le $match.Count) { Exit-Result 1 'Result: not fixed - it is the only certificate in NTAuth, and the directory does not accept an empty list. Put the certificate of the CA that stays into NTAuth first (certutil -dspublish -f <its certificate file> NTAuthCA), then run the script again. Nothing was changed.' }
$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (,[byte[]]$match[0])
if ($cert.NotAfter -gt (Get-Date) -and -not $NoValidCertificateLeft) { Exit-Result 1 ('Result: not fixed - the CA certificate {0} is valid until {1:yyyy-MM-dd}, so logon certificates the CA issued may still be valid and stop working. Run again with -NoValidCertificateLeft only when you know that no certificate it issued is still valid. Nothing was changed.' -f $want, $cert.NotAfter) }
# 2. Backup: every NTAuth certificate as a file.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$i = 0; foreach ($v in $vals) { $i++; [IO.File]::WriteAllBytes((Join-Path $BackupPath ('NTAuth-{0}-{1}.cer' -f $i, (Get-Thumb $v))), [byte[]]$v) }
$mine = Join-Path $BackupPath ('removed-{0}.cer' -f $want); [IO.File]::WriteAllBytes($mine, [byte[]]$match[0])
if (-not (Test-Path -LiteralPath $mine)) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0} ({1} file(s))' -f $BackupPath, $i)
$undo = "Undo: `$nt = [adsi]'LDAP://CN=NTAuthCertificates,{0}'; `$nt.PutEx(3, 'cACertificate', @(,[byte[]][IO.File]::ReadAllBytes('{1}'))); `$nt.SetInfo()" -f ($pks -replace "'", "''"), ($mine -replace "'", "''")
# 3. Change: one write, which the directory takes as a whole or not at all. After an error, what the list holds then decides.
$refused = ''
foreach ($m in $match) { [void]$nt.PutEx(4, 'cACertificate', @(, [byte[]]$m)) }
try { [void]$nt.SetInfo() } catch { $refused = $_.Exception.Message.Trim() }
$readBack = {
    $now = [ADSI]('LDAP://CN=NTAuthCertificates,{0}' -f $pks); $now.RefreshCache(@('cACertificate'))
    foreach ($v in $now.Properties['cACertificate']) { if ($v -is [byte[]] -and $v.Length -gt 1) { Get-Thumb $v } }
}
if ($refused) {
    try { $held = @(& $readBack) } catch { Exit-Result 2 ('Result: stopped partway - the directory answered the change with an error ({0}) and the list could not be read again. The state before the change is in {1}.' -f $refused, $BackupPath) }
    if ($held -contains $want) { $undo = ''; Exit-Result 1 ('Result: not fixed - the directory did not accept the change: {0} Nothing was changed.' -f $refused) }
}
$changed = $true
# 4. Verify, in the directory itself.
$held = @(& $readBack)
Write-Output ('After: NTAuth holds {0} certificate(s)' -f $held.Count)
if ($held -contains $want) { Exit-Result 2 ('Result: stopped partway - the certificate is still in NTAuth. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - NTAuth no longer trusts the retired CA for logon. Clients drop it at their next autoenrolment refresh (certutil -pulse on a client starts one).'
```

## BUILD-4 (2026-12-02): fix scripts for the third sub CA across two trees, its firewall, a computer's DNS view and a member's time source

Proven in session BUILD-4 Part E3 on the build of `docs/LAB-BUILD.md` sections 11 and 12 (`Example-Sub-CA3` on `sub-ca03.branch.example.test`,
a member of the second tree `branch.example.test`; NDES on `ndes01` now uses it), with the NIGHT-1 procedure: write-ahead ledger, inject,
check on the server, product runs as `CORP\std-user` and `CORP\pki-admin`, the script, the script again ("nothing to do"), the undo, the
script again, a final run equal to the baseline. Results per scenario: `docs/SCENARIOS.md` section 3.12. Three earlier scripts were proven
again on the new CA across the two trees, unchanged: RP-01 (its service stopped), RP-15 (the NDES pool stopped) and RP-35 (the NDES
device template unpublished). RP-45 is not offered yet: the product does not detect its fault (defect B4-17). RP-42 is offered since E4 added the Cert Publishers check (B4-12), proven live the same day.

### RP-42: Add an Enterprise CA to the Cert Publishers group of another domain of the forest (`Add-CaToCertPublishers.ps1`)
- Offered by the product: yes ("Copy fix script"), only on a finding whose run confirmed the cause it repairs (`ca-not-in-cert-publishers`; docs/FIX-MODE.md section 12).
- Repairs (cause):  `ca-not-in-cert-publishers`; class Repair
- Applies to:        `CONFIG_MISMATCH`, category `CA`, topic `CA_NOT_CERT_PUBLISHER`.
- Where to run:      On a domain-joined management computer, in Windows PowerShell 5.1, as that account.
- Rights needed:     A Domain Admin of the domain whose group changes (or an account delegated to manage that group).
- Why it happens:    Setup adds the CA's computer account only to the Cert Publishers group of its own domain; the group of every other domain of the forest is changed by hand, or a clean-up removed the CA from it.
- Why the fix works: Cert Publishers (a domain local group) holds the write right on the userCertificate attribute of that domain's users and computers; members can come from any domain of the forest.
- Safety:            It adds only the one CA computer account, found by the CA's host name in its Enrollment Services object and in the global catalog, and writes the current member list to a file first. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-CAName` (required): The CA's name (its Enrollment Services object), from the finding, for example Example-Sub-CA3. · `-Domain` (required): The DNS name of the domain whose Cert Publishers group should hold the CA, from the finding, for example corp.example.test. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-42-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the member list written before the change (created when needed).
- How to verify:     The script ends with "Result: fixed" only when the CA is a member; a second run says "Result: nothing to do". The CA uses the membership after a restart of Certificate Services (or within about 10 hours); then a certificate it issues to a user or computer of that domain is published to the object (no event 80 on the CA).
- How to undo:       Run the line the script printed after "Undo:". It removes the CA computer account from that domain's Cert Publishers group again (only for a test).
- Risk:              Low: the CA gets only the publishing right that every Enterprise CA is meant to have in each domain of the forest.
- Restart impact:    None: nothing restarts; the CA uses the membership at its next sign-in to the directory (a restart of Certificate Services applies it at once).
- Proven in lab (NIGHT-3): inject 2026-12-10 · detect 2026-12-10 (Warning CONFIG_MISMATCH with the confirmed cause, both accounts, old and new build) · fix 2026-12-10 · verify 2026-12-10 · undo 2026-12-10 (the fault is the lab baseline (the CA not a member); refused with exit code 1 and nothing changed: a CA name and a domain that do not exist; fixed (exit 0), the health check then showed Pass; the printed undo line run, then the script again (exit 0); a second run said nothing to do (exit 0); restored with the undo line, the member list hash-equal to before; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only)
- Earlier sessions:
  - Proven in lab (FIX-8): inject 2026-12-06 · detect 2026-12-06 · fix 2026-12-06 · verify 2026-12-06 · undo 2026-12-06 (the member removed again (the HowToUndo; the lab baseline lacks it), then the script again; a second run said nothing to do; the baseline restored after the cycle; backup folder under %ProgramData% for Administrators and SYSTEM only)
  - Proven in lab (BUILD-4): inject 2026-12-02 · detect 2026-12-02 · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (removing the member again (the injection) is the undo; the script then added it back)

```powershell
<#
Fix: the computer account of an Enterprise CA is not a member of the Cert Publishers group of a domain of the forest, so the CA cannot
publish certificates to the user and computer objects of that domain (it issues them, but the directory copy is missing; event 80 on
the CA) (fix script RP-42). Setup adds the CA only to the Cert Publishers group of its own domain.
Run on a domain-joined management computer in Windows PowerShell 5.1, as an account that may change the group in the target domain
(a Domain Admin of that domain).
Example: .\Add-CaToCertPublishers.ps1 -CAName Example-Sub-CA3 -Domain corp.example.test

Why the fault happens: setup joins the CA's own domain only; the group of another domain was never changed, or a clean-up removed it.
Why the fix works: Cert Publishers (a domain local group) holds the write right on userCertificate of that domain's users and computers
(AdminSDHolder and the default schema security); its members may publish there. Members can come from any domain of the forest.
Safety: it adds only the one CA computer account, found by the CA's host name in the Enrollment Services object and the global catalog;
it writes the current member list to a file first. The CA uses the new membership after its next logon to the directory (restart of
Certificate Services, or the next ticket renewal within about 10 hours).
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the member list before the change is in
the backup folder the script printed, and the printed undo line removes the member again).
Undo: the script prints the exact command at the end ("Undo: ..."): it removes the CA's computer account from the group again.
#>
[CmdletBinding()]
param(
    # The CA's name (its Enrollment Services object), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # The DNS name of the domain whose Cert Publishers group should hold the CA, from the finding.
    [Parameter(Mandatory = $true)][string]$Domain,
    # Folder for the member list written before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-42-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# CA names in directory paths (RFC 4514): a name is escaped before it goes into a path, so a CA whose name holds a
# comma, a plus sign or another special character is found under its own name, never under another one.
function ConvertTo-RdnValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Value.Length; $i++) {
        $ch = $Value[$i]
        if ('\,+"<>;='.IndexOf($ch) -ge 0 -or ($i -eq 0 -and ($ch -eq '#' -or $ch -eq ' ')) -or ($i -eq $Value.Length - 1 -and $ch -eq ' ')) { [void]$sb.Append('\') }
        [void]$sb.Append($ch)
    }
    return $sb.ToString()
}
# A value inside a directory search filter (RFC 4515).
function ConvertTo-FilterValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) { if ('\*()'.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat('\{0:x2}', [int]$ch) } else { [void]$sb.Append($ch) } }
    return $sb.ToString()
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
# 1. Precheck (read-only): the CA, its host, its computer account, the group.
$caPath = 'LDAP://' + ('CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,{1}' -f (ConvertTo-RdnValue $CAName), $cfg).Replace('/', '\/')
if (-not [ADSI]::Exists($caPath)) { Exit-Result 1 ('Result: not fixed - no Enterprise CA named {0} in this forest (use the CA name from the finding). Nothing was changed.' -f $CAName) }
$caHost = [string]([ADSI]$caPath).Properties['dNSHostName'].Value
if (-not $caHost) { Exit-Result 1 'Result: not fixed - the CA object names no host, so its computer account cannot be found. Nothing was changed.' }
# The whole global catalog (every tree of the forest, not only the forest root domain's subtree).
$gc = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().FindGlobalCatalog().GetDirectorySearcher()
$gc.Filter = '(&(objectCategory=computer)(dNSHostName={0}))' -f (ConvertTo-FilterValue $caHost)
[void]$gc.PropertiesToLoad.AddRange(@('distinguishedName', 'objectSid'))
$hits = @($gc.FindAll())
if ($hits.Count -ne 1) { Exit-Result 1 ('Result: not fixed - {0} computer account(s) found for {1} in the global catalog (expected 1). Nothing was changed.' -f $hits.Count, $caHost) }
$caDn = [string]$hits[0].Properties['distinguishedname'][0]
$caSid = (New-Object Security.Principal.SecurityIdentifier([byte[]]$hits[0].Properties['objectsid'][0], 0)).Value
$domSidBytes = $null
try { $domSidBytes = [byte[]](([ADSI]('LDAP://{0}' -f $Domain)).Properties['objectSid'].Value) } catch { $domSidBytes = $null }
if ($null -eq $domSidBytes) { Exit-Result 1 ('Result: not fixed - the domain {0} could not be read (use the DNS name of a domain of this forest, from the finding). Nothing was changed.' -f $Domain) }
$domSid = (New-Object Security.Principal.SecurityIdentifier($domSidBytes, 0)).Value
$groupPath = 'LDAP://{0}/<SID={1}-517>' -f $Domain, $domSid
$group = [ADSI]$groupPath
$members = @($group.Properties['member'] | ForEach-Object { [string]$_ })
Write-Output ('Before: CA {0} on {1} = {2}; {3}\Cert Publishers has {4} member(s); the CA is a member: {5}' -f $CAName, $caHost, $caDn, $Domain, $members.Count, ($members -contains $caDn))
if ($members -contains $caDn) { Exit-Result 0 'Result: nothing to do - the CA is already a member.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$file = Join-Path $BackupPath ('CertPublishers-{0}-before.txt' -f $Domain)
Set-Content -Path $file -Value $members -Encoding UTF8
if (-not (Test-Path -LiteralPath $file)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup: {0}' -f $file)
# 3. Change.
$undo = 'Undo: ([ADSI]''{0}'').Remove(''LDAP://<SID={1}>'')' -f $groupPath, $caSid
$changed = $true
$group.Add(('LDAP://<SID={0}>' -f $caSid))
# 4. Verify.
$group.RefreshCache(@('member'))
$after = @($group.Properties['member'] | ForEach-Object { [string]$_ })
Write-Output ('After: {0}\Cert Publishers has {1} member(s)' -f $Domain, $after.Count)
if ($after -notcontains $caDn) { Exit-Result 2 ('Result: stopped partway - the CA is still not a member after the change. The member list before the change is in {0}.' -f $file) }
Exit-Result 0 ('Result: fixed - {0} may publish certificates to the objects of {1}. It uses the membership after a restart of Certificate Services on {2} (or within about 10 hours).' -f $CAName, $Domain, $caHost)
```

### RP-43: Turn off a Windows Firewall block rule you name on the CA host's RPC ports (`Fix-CaFirewallBlock.ps1`)
- Offered by the product: no, under revision: Repaired in FIX-6 for AUDIT-6B A6B-09 (the script lists the rules and stops; it changes only a rule named with -RuleName, refuses a rule that blocks more than the CA ports, says High risk and prints an undo) and re-proven in the lab in FIX-6. Not offerable while its cause cannot be confirmed: a timeout on TCP 135 is a symptom, and reading the CA host's firewall rules needs an owner decision (docs/ROADMAP.md, engine gaps). Waits for that, for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `ca-host-firewall-block`; class Repair
- Applies to:        `TIMEOUT`, category `CA`, topic `NETWORK_TIMEOUT`, message like "*does not accept RPC connections*".
- Where to run:      On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window. When nothing on the CA host blocks the address, the block is in a network firewall between the two computers.
- Rights needed:     Local administrator on the CA host.
- Why it happens:    A block rule added by hand or by a hardening script (often for a whole subnet) also covers the ports that AD CS setup opened with its own allow rules (group "Certification Authority"); in Windows Firewall a block rule wins over an allow rule. Or the CA's own allow rules were turned off.
- Why the fix works: With no block rule covering TCP 135 and the CA's RPC ports for that address, and the CA's allow rules on, the endpoint mapper and certsrv.exe accept the connection again.
- Safety:            The script first only lists the local block rules that cover the address on the CA's RPC ports (and the CA's own allow rules that are off) and stops. It changes only rules named with -RuleName that are on that list, refuses a block rule that blocks more than the CA ports (any port, or other ports beside them) and every Group Policy rule, disables rules (never deletes them) and exports the whole firewall policy first. Security tools: it turns off a firewall rule on a tier-0 server; monitoring may report it, which is expected. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-FromAddress` (required): The IPv4 address of a computer that cannot reach the CA (for example the computer the health check ran on). · `-RuleName` (optional): The name (not the display name) of each rule to change, from the list the first run prints. Without it the script only lists the rules. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-43-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the firewall policy export. Under ProgramData, not TEMP: TEMP is per account and cleaned by tools. Delete it when the undo is no longer needed (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).
- How to verify:     Without -RuleName the script lists the rules and ends with "Result: nothing changed". With it, it ends with "Result: fixed" only when the named rules are in their new state, no other local rule still blocks that address and the endpoint mapper listens; a second run says "Result: nothing to do". Then, on the computer that failed: certutil -config "<host>\<CA name>" -ping, and run the health check: the CA is read again.
- How to undo:       Run the line the script printed after "Undo:". It turns each rule the script changed back to its old state. The whole policy export (netsh advfirewall import) is a last resort: it replaces every rule.
- Risk:              High: a block rule on a CA host is often deliberate (tiering: only a management network may reach the CA), and turning it off opens the CA's RPC ports to every address the rule covered. The script lists the rules first and changes only a rule you name after checking it with its owner, never one that blocks more than the CA ports.
- Restart impact:    None: firewall rules apply at once; nothing restarts.
- Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line run, the fault back, then the script again; listed and stopped without -RuleName; refused: a wide rule (more than the CA ports), a name not on the list, a host without Certificate Services, a second run)
- Earlier sessions:
  - Proven in lab (BUILD-4): inject 2026-12-02 · detect 2026-12-02 (Fail `TIMEOUT`, topic `NETWORK_TIMEOUT`, "does not accept RPC connections (TCP 135)" (administrator and normal user)) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (turning the block rule on again brought the fault back; a disabled CA allow rule was turned on by the script; an address the rule does not cover gives "nothing to do")

```powershell
<#
Fix: a Windows Firewall rule on the CA host blocks the CA's RPC/DCOM ports (TCP 135 and the dynamic RPC ports) for some computers, so
they cannot enrol, ping or manage the CA ("The RPC server is unavailable"), while computers elsewhere still can (fix script RP-43).
Run on the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.
First run (lists only): .\Fix-CaFirewallBlock.ps1 -FromAddress 192.0.2.25
Then, for a rule you have checked: .\Fix-CaFirewallBlock.ps1 -FromAddress 192.0.2.25 -RuleName '<rule name from the list>'

Why the fault happens: a block rule added by hand or by a hardening script (often for a whole subnet) also covers the ports that AD CS
setup opened with its own allow rules (group "Certification Authority"); in Windows Firewall a block rule wins over an allow rule.
Or the CA's own allow rules were turned off.
Why the fix works: with no block rule covering TCP 135 and the CA's RPC ports for that address, and the CA's allow rules on, the
endpoint mapper and certsrv.exe accept the connection again.
Safety: a block rule on a CA host is often deliberate (tiering). Without -RuleName the script only lists the local block rules that
cover the address on the CA's RPC ports, and the CA's own allow rules that are off, and stops. It changes only rules named with -RuleName
that are on that list; it refuses a block rule that blocks more than the CA ports (any port, or other ports beside them: narrow that
rule yourself) and every Group Policy rule (change it in the GPO). It disables rules (never deletes them) and exports the whole
firewall policy first.
Security tools: the script turns off a firewall rule on a tier-0 server; monitoring may report it, which is expected.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ...").
#>
[CmdletBinding()]
param(
    # The IPv4 address of a computer that cannot reach the CA (for example the computer the health check ran on).
    [Parameter(Mandatory = $true)][string]$FromAddress,
    # The name (not the display name) of each rule to change, from the list the first run prints. Without it the script only lists the rules.
    [string[]]$RuleName = @(),
    # Folder for the firewall policy export (created when needed). Under ProgramData, not TEMP: TEMP is per account and cleaned by tools.
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-43-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$from = [Net.IPAddress]::Parse($FromAddress)
if ($from.AddressFamily -ne 'InterNetwork') { Exit-Result 1 'Result: not fixed - give an IPv4 address. Nothing was changed.' }
function ConvertTo-UInt32([Net.IPAddress]$A) { $b = $A.GetAddressBytes(); [Array]::Reverse($b); [BitConverter]::ToUInt32($b, 0) }
$f = ConvertTo-UInt32 $from
# $true: the rule's remote address covers -FromAddress; $false: it does not; $null: a keyword this script does not judge.
function Test-Covers([string[]]$Remote) {
    foreach ($r in $Remote) {
        if ($r -eq 'Any') { return $true }
        if ($r -match '^\d+\.\d+\.\d+\.\d+$') { if ((ConvertTo-UInt32 ([Net.IPAddress]::Parse($r))) -eq $f) { return $true }; continue }
        if ($r -match '^(\d+\.\d+\.\d+\.\d+)/(\d+\.\d+\.\d+\.\d+)$') {
            $m = ConvertTo-UInt32 ([Net.IPAddress]::Parse($Matches[2])); if (((ConvertTo-UInt32 ([Net.IPAddress]::Parse($Matches[1]))) -band $m) -eq ($f -band $m)) { return $true }; continue }
        if ($r -match '^(\d+\.\d+\.\d+\.\d+)/(\d+)$') {
            $m = if ([int]$Matches[2] -eq 0) { [uint32]0 } else { [uint32]([uint64]0xFFFFFFFF -shl (32 - [int]$Matches[2]) -band 0xFFFFFFFF) }
            if (((ConvertTo-UInt32 ([Net.IPAddress]::Parse($Matches[1]))) -band $m) -eq ($f -band $m)) { return $true }; continue }
        if ($r -match '^(\d+\.\d+\.\d+\.\d+)-(\d+\.\d+\.\d+\.\d+)$') {
            if ($f -ge (ConvertTo-UInt32 ([Net.IPAddress]::Parse($Matches[1]))) -and $f -le (ConvertTo-UInt32 ([Net.IPAddress]::Parse($Matches[2])))) { return $true }; continue }
        if ($r -match ':') { continue }
        return $null
    }
    return $false
}
# A port entry that belongs to the CA: the endpoint mapper (135, RPCEPMap), RPC, or dynamic RPC ports (49152-65535).
function Test-CaPort([string]$p) {
    if ($p -in @('RPC', 'RPCEPMap', '135')) { return $true }
    if ($p -match '^\d+$') { return ([int]$p -ge 49152) }
    if ($p -match '^(\d+)-(\d+)$') { return ([int]$Matches[1] -ge 49152 -and [int]$Matches[2] -le 65535) }
    return $false
}
# $true when the port filter reaches the endpoint mapper (135), the dynamic RPC ports or every port.
function Test-RpcPorts($Pf) {
    if ($Pf.Protocol -notin @('TCP', 'Any', '6')) { return $false }
    foreach ($p in @($Pf.LocalPort)) {
        if ($p -in @('Any', 'RPC', 'RPCEPMap', '135')) { return $true }
        if ($p -match '^(\d+)-(\d+)$' -and (([int]$Matches[1] -le 135 -and [int]$Matches[2] -ge 135) -or ([int]$Matches[2] -ge 49152 -and [int]$Matches[1] -le 65535))) { return $true }
        if ($p -match '^\d+$' -and [int]$p -ge 49152) { return $true }
    }
    return $false
}
# 1. Precheck (read-only): list what blocks the address on the CA ports; without -RuleName stop there.
if (-not (Get-Service CertSvc -ErrorAction SilentlyContinue)) { Exit-Result 1 'Result: not fixed - Certificate Services is not installed on this computer: run the script on the CA host. Nothing was changed.' }
function Get-Blocks {
    $list = New-Object System.Collections.ArrayList
    foreach ($r in @(Get-NetFirewallRule -PolicyStore ActiveStore -Direction Inbound -Action Block -Enabled True -ErrorAction SilentlyContinue)) {
        $pf = $r | Get-NetFirewallPortFilter; $ap = $r | Get-NetFirewallApplicationFilter
        $certsrv = ($ap.Program -match 'certsrv\.exe$')
        if (-not ((Test-RpcPorts $pf) -or ($certsrv -and $pf.Protocol -in @('TCP', 'Any', '6')))) { continue }
        $remote = @(($r | Get-NetFirewallAddressFilter).RemoteAddress)
        $cov = Test-Covers $remote
        if ($cov -eq $false) { continue }
        $wide = -not $certsrv -and ($pf.Protocol -notin @('TCP', '6') -or @(@($pf.LocalPort) | Where-Object { -not (Test-CaPort $_) }).Count -gt 0)
        $local = ([string]$r.PolicyStoreSourceType -eq 'Local')
        $line = '{0} ("{1}"; protocol {2}; ports {3}; program {4}; from {5}; source {6}{7})' -f $r.Name, $r.DisplayName, $pf.Protocol, (@($pf.LocalPort) -join ','), $ap.Program, ($remote -join ','), $r.PolicyStoreSourceType, $(if ($local) { '' } else { ' ' + $r.PolicyStoreSource })
        [void]$list.Add([pscustomobject]@{ Name = [string]$r.Name; Line = $line; Wide = $wide; Local = $local; Judged = ($null -ne $cov) })
    }
    return @($list)
}
$blocks = @(Get-Blocks)
$allowAll = @(Get-NetFirewallRule -Name 'Microsoft-Windows-CertificateServices-CertSvc-*' -ErrorAction SilentlyContinue)
$allowOff = @($allowAll | Where-Object { $_.Enabled -ne 'True' })
Write-Output ('Before: CA allow rules {0} ({1} off); block rules covering {2} on the CA ports: {3}' -f $allowAll.Count, $allowOff.Count, $FromAddress, $blocks.Count)
foreach ($b in $blocks) {
    $note = $(if (-not $b.Local) { 'Group Policy: change it in that GPO' } elseif (-not $b.Judged) { 'address keyword this script does not judge: check it yourself' } elseif ($b.Wide) { 'covers more than the CA ports: never changed by this script, narrow it yourself' } else { 'can be named with -RuleName' })
    Write-Output ('  block rule: {0} - {1}' -f $b.Line, $note)
}
foreach ($a in $allowOff) { Write-Output ('  CA allow rule that is off: {0} ("{1}") - can be named with -RuleName' -f $a.Name, $a.DisplayName) }
if ($allowAll.Count -eq 0) { Exit-Result 1 'Result: not fixed - the CA''s built-in allow rules (group "Certification Authority") are missing; they come back when AD CS is reinstalled, or add allow rules for certsrv.exe and the endpoint mapper. Nothing was changed.' }
if ($blocks.Count -eq 0 -and $allowOff.Count -eq 0) { Exit-Result 0 'Result: nothing to do - no firewall rule on this CA host blocks that address on the CA ports, and the CA''s allow rules are on (look at network firewalls between the two computers).' }
if (@($RuleName).Count -eq 0) { Exit-Result 1 ('Result: not fixed - nothing was changed: {0} rule(s) listed above. A block rule on a CA host is often deliberate: check each with its owner, then run again with -RuleName ''<name>'' for the rule(s) to change.' -f ($blocks.Count + $allowOff.Count)) }
$toDisable = @(); $toEnable = @()
foreach ($n in @($RuleName)) {
    $b = @($blocks | Where-Object { $_.Name -eq $n })[0]
    $a = @($allowOff | Where-Object { $_.Name -eq $n })[0]
    if ($null -ne $b) {
        if (-not $b.Local) { Exit-Result 1 ('Result: not fixed - {0} comes from Group Policy: change it in that GPO. Nothing was changed.' -f $n) }
        if (-not $b.Judged) { Exit-Result 1 ('Result: not fixed - {0} uses an address keyword this script does not judge: check and change it yourself. Nothing was changed.' -f $n) }
        if ($b.Wide) { Exit-Result 1 ('Result: not fixed - {0} covers more than the CA ports: turning it off would open every port it blocks. Narrow it to the ports it should block instead. Nothing was changed.' -f $n) }
        $toDisable += $b
    }
    elseif ($null -ne $a) { $toEnable += $a }
    else {
        $r = Get-NetFirewallRule -Name $n -ErrorAction SilentlyContinue
        if ($null -ne $r -and (($r.Action -eq 'Block' -and $r.Enabled -ne 'True') -or ($r.Name -like 'Microsoft-Windows-CertificateServices-CertSvc-*' -and $r.Enabled -eq 'True'))) { Write-Output ('{0} is in that state already.' -f $n); continue }
        Exit-Result 1 ('Result: not fixed - {0} is not one of the rules listed above (a block rule covering {1} on the CA ports, or a CA allow rule that is off). Nothing was changed.' -f $n, $FromAddress)
    }
}
if ($toDisable.Count -eq 0 -and $toEnable.Count -eq 0) { Exit-Result 0 'Result: nothing to do - the rules named are in that state already.' }
# 2. Backup: the whole firewall policy.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$file = Join-Path $BackupPath 'firewall-before.wfw'
$out = & netsh.exe advfirewall export $file
if (-not (Test-Path -LiteralPath $file)) { Exit-Result 1 ('Result: not fixed - the firewall export failed: {0}. Nothing was changed.' -f ($out -join ' ')) }
Write-Output ('Backup: {0}' -f $file)
$undoCmds = @(); foreach ($b in $toDisable) { $undoCmds += ("Enable-NetFirewallRule -Name '{0}'" -f $b.Name.Replace("'", "''")) }; foreach ($a in $toEnable) { $undoCmds += ("Disable-NetFirewallRule -Name '{0}'" -f $a.Name.Replace("'", "''")) }
$undoLine = 'Undo: ' + ($undoCmds -join '; ')
# 3. Change: only the rules named.
$changed = $true
$undo = $undoLine
foreach ($b in $toDisable) { Disable-NetFirewallRule -Name $b.Name; Write-Output ('Disabled block rule {0}' -f $b.Name) }
foreach ($a in $toEnable) { Enable-NetFirewallRule -Name $a.Name; Write-Output ('Enabled CA allow rule {0}' -f $a.Name) }
# 4. Verify: the named rules changed; what still blocks; the endpoint mapper listens.
$bad = @($toDisable | Where-Object { (Get-NetFirewallRule -Name $_.Name).Enabled -eq 'True' }) + @($toEnable | Where-Object { (Get-NetFirewallRule -Name $_.Name).Enabled -ne 'True' })
$left = @(Get-Blocks); $offLeft = @(Get-NetFirewallRule -Name 'Microsoft-Windows-CertificateServices-CertSvc-*' | Where-Object { $_.Enabled -ne 'True' })
$listen = @(Get-NetTCPConnection -LocalPort 135 -State Listen -ErrorAction SilentlyContinue).Count -gt 0
Write-Output ('After: {0} named rule(s) not changed; {1} block rule(s) still cover {2} on the CA ports; {3} CA allow rule(s) off; endpoint mapper listening: {4}' -f $bad.Count, $left.Count, $FromAddress, $offLeft.Count, $listen)
if ($bad.Count -gt 0 -or -not $listen) { Exit-Result 2 'Result: stopped partway - see the After line; the undo line below puts the old state back.' }
if ($left.Count -gt 0 -or $offLeft.Count -gt 0) { Exit-Result 2 ('Result: stopped partway - the rules named are changed, but others listed by a new run still block {0} or are off: run the check again and fix those too.' -f $FromAddress) }
Exit-Result 0 ('Result: fixed - this CA host no longer blocks {0} on the CA ports. Check from that computer: certutil -config "<host>\<CA name>" -ping' -f $FromAddress)
```

### RP-44: Make this computer resolve a PKI name as the domain's DNS server does (a local rule sends the name elsewhere) (`Fix-DnsClientView.ps1`)
- Offered by the product: no, under revision: Repaired in FIX-6 for AUDIT-6B A6B-13: the precheck changes nothing (no cache clear); only a local rule whose own name servers answer differently from the domain's DNS server is removed; rules with DNSSEC or DirectAccess settings are refused; every property is backed up and an undo command is printed. Not offerable while its cause cannot be confirmed (docs/ROADMAP.md, engine gaps: the run reads no NRPT rule). Proven in the lab in FIX-6 (both accounts saw the name fail on this computer; the cause is not confirmable yet). Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `local-nrpt-rule-wrong`; class Repair
- Applies to:        `DNS_FAIL`, category `CDP`, topic `DNS_NO_ANSWER`; or `DNS_FAIL`, category `AIA`, topic `DNS_NO_ANSWER`.
- Where to run:      On the computer where the name fails (the one the health check ran on), in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the computer where the name fails.
- Why it happens:    A local Name Resolution Policy Table rule (often left from a VPN or DirectAccess test), a DNS server on a network adapter that forwards elsewhere, or a hosts file entry overrides the domain's DNS on this one computer; other computers are fine, so it looks like a missing record.
- Why the fix works: With no local rule that sends the name elsewhere, Windows asks the adapter's DNS servers, which answer as the domain's DNS server does.
- Safety:            It first proves with a direct query that the domain's DNS server answers the name (otherwise the record is really missing and it changes nothing); the precheck changes nothing. It removes only a local NRPT rule that covers the name and whose own servers answer it differently, never one with DNSSEC or DirectAccess settings, after saving every property; Group Policy rules, adapter DNS servers and hosts entries are named, never changed. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-Name` (required): The DNS name that fails on this computer, from the finding, for example pki.corp.example.test. · `-DnsServer` (optional; default `''`): A DNS server that answers for the domain; empty means a domain controller of this computer's domain, found by the DC locator. · `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-44-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the copy of the removed rules (created when needed).
- How to verify:     The script ends with "Result: fixed" only when the name resolves as the domain's DNS server answers it; a second run says "Result: nothing to do". Then run the health check again on this computer: the addresses on that host answer.
- How to undo:       Run the line the script printed after "Undo:": it adds the removed rule(s) again with the same namespace, name servers, comment, display name and encoding.
- Risk:              Low: it removes only local name-resolution rules for this one name on this one computer, after saving them.
- Restart impact:    None: the DNS client uses the change at once (the script clears its cache); nothing restarts.
- Proven in lab (FIX-6): inject 2026-12-05 · detect 2026-12-05 · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (the printed undo line put the local rule back with every property, the fault back and seen again, then the script again; a second run and a healthy name said nothing to do; refused a rule with DNSSEC settings (named it, nothing changed) and a name the domain's DNS server does not answer (RP-03))
- Earlier sessions:
  - Proven in lab (BUILD-4): inject 2026-12-02 · detect 2026-12-02 (Fail `DNS_FAIL`, topic `DNS_NO_ANSWER` (administrator and normal user); its first cause was wrong, B4-16) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (the removed rule was added back from the backup file (the fault returned) and the script fixed it again)

```powershell
<#
Fix: a PKI name (a CDP/AIA alias, a CA host) does not resolve, or resolves differently, on THIS computer, while the domain's DNS server
answers it correctly: this computer asks the wrong DNS server for it (a Name Resolution Policy Table rule that sends the name or its
domain to another server, a DNS server on a network adapter that forwards elsewhere, or a hosts file entry) (fix script RP-44).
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
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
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
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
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
if ($want.Count -eq 0) { Exit-Result 1 ('Result: not fixed - the domain''s DNS server {0} does not answer {1} either: the record is missing (add it, see RP-03). Nothing was changed.' -f $DnsServer, $Name) }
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
if ($special.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the local NRPT rule(s) {0} send the name elsewhere but carry DNSSEC or DirectAccess settings: change them by hand. Nothing was changed.' -f (($special | ForEach-Object { $_.Name }) -join ', ')) }
if ($wrong.Count -eq 0) {
    if (($have -join ',') -eq ($want -join ',')) { Exit-Result 0 'Result: nothing to do - this computer resolves the name as the domain''s DNS server does, and no local NRPT rule sends it elsewhere.' }
    Exit-Result 1 'Result: not fixed - no local NRPT rule sends the name to a server that answers differently; fix the item(s) listed above (a stale cache entry clears itself, or with Clear-DnsClientCache). Nothing was changed.'
}
# 2. Backup: every property of each rule to remove, and the command that puts it back.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$file = Join-Path $BackupPath 'nrpt-rules-removed.xml'
$wrong | Export-Clixml -LiteralPath $file
if (-not (Test-Path -LiteralPath $file)) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0}' -f $file)
$q = { param($s) "'" + ([string]$s -replace "'", "''") + "'" }
$undo = 'Undo: ' + (($wrong | ForEach-Object { 'Add-DnsClientNrptRule -Namespace {0} -NameServers {1}{2}{3} -NameEncoding {4}' -f ((@($_.Namespace) | ForEach-Object { & $q $_ }) -join ','), ((@($_.NameServers) | ForEach-Object { & $q $_ }) -join ','), $(if ($_.Comment) { ' -Comment ' + (& $q $_.Comment) } else { '' }), $(if ($_.DisplayName) { ' -DisplayName ' + (& $q $_.DisplayName) } else { '' }), $_.NameEncoding }) -join '; ') + '; Clear-DnsClientCache'
# 3. Change: only the wrong rule(s); then the cache, so the next lookup uses the domain's servers.
$changed = $true
foreach ($r in $wrong) { Remove-DnsClientNrptRule -Name $r.Name -Force; Write-Output ('Removed local NRPT rule {0}' -f $r.Name) }
Clear-DnsClientCache
# 4. Verify.
$after = @(Get-Answer '')
Write-Output ('After: this computer answers {0}' -f $(if ($after.Count) { $after -join ',' } else { 'nothing' }))
if (($after -join ',') -ne ($want -join ',')) { Exit-Result 2 ('Result: stopped partway - the name still resolves differently; fix the other item(s) listed above. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} resolves on this computer as the domain''s DNS server answers it.' -f $Name)
```

### RP-45: Make a domain member take its time from the domain hierarchy again (`Fix-MemberTimeSource.ps1`)
- Offered by the product: no, under revision: No check of the product finds this fault yet (docs/SCENARIOS.md section 2.3, B4-17): the script returns once a check finds a member that follows a manual time source and the cycle is proven again. NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.
- Repairs (cause):  `member-time-source-manual`; class Repair
- Applies to:        .
- Where to run:      On the member named in the finding (never on a domain controller), in an elevated Windows PowerShell 5.1 window.
- Rights needed:     Local administrator on the member.
- Why it happens:    Someone ran "w32tm /config /manualpeerlist:... /syncfromflags:manual" on the member (copied from the steps for the forest root PDC emulator, or to work around a time problem), or an image carried that setting.
- Why the fix works: With /syncfromflags:DOMHIER the Windows Time service (type NT5DS) takes its time from a domain controller of its domain, which follows the forest's time hierarchy, as Microsoft documents for every domain member.
- Safety:            It changes only the local Windows Time configuration of this member, after exporting the W32Time registry key; it refuses on a domain controller and when Group Policy sets the time source; it never sets the clock by hand. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.
- Parameters:        `-BackupPath` (optional; default `(Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-45-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))`): Folder for the export of the W32Time registry key (created when needed). · `-TimeoutSeconds` (optional; default `60`): How long to wait for the first synchronisation with a domain controller, in seconds.
- How to verify:     The script ends with "Result: fixed" only when the time source is a domain controller of the computer's domain; a second run says "Result: nothing to do". Also: w32tm /query /source, and w32tm /stripchart /computer:<domain controller> /samples:3.
- How to undo:       Run the line the script printed after "Undo:": it imports the saved time service settings and tells the service to read them; only for a test.
- Risk:              Low: the member follows the time of its domain controllers, as Microsoft documents for every member; the clock is never set by hand.
- Restart impact:    None: the Windows Time service reads the new setting at once (w32tm /config /update); nothing restarts.
- Proven in lab (FIX-6): inject 2026-12-05 · detect not detected: no check yet (B4-17) · fix 2026-12-05 · verify 2026-12-05 · undo 2026-12-05 (on a member: the printed undo line put the manual peer back (Type NTP), then the script again; a second run said nothing to do; the source after the fix is a domain controller of the domain)
- Earlier sessions:
  - Proven in lab (BUILD-4): inject 2026-12-02 · detect: not detected by the product (B4-17; both accounts) · fix 2026-12-02 · verify 2026-12-02 · undo 2026-12-02 (reg import of the script's own backup brought the manual source back; the script fixed it again; it refused on a domain controller before changing anything)

```powershell
<#
Fix: a domain member (here a CA host or another PKI server) takes its time from a manually set NTP server instead of the domain
hierarchy, so its clock can drift away from the domain controllers': Kerberos fails beyond 5 minutes, and a CA stamps certificates and
CRLs with a wrong time (fix script RP-45).
Run on the member computer named in the finding (never on a domain controller), in an elevated Windows PowerShell 5.1 window.
Example: .\Fix-MemberTimeSource.ps1

Why the fault happens: someone ran "w32tm /config /manualpeerlist:... /syncfromflags:manual" on the member (copied from the steps for
the forest root PDC emulator, or to work around a time problem), or an image carried that setting.
Why the fix works: with /syncfromflags:DOMHIER the Windows Time service (type NT5DS) takes its time from a domain controller of its
domain, which follows the forest's time hierarchy, as Microsoft documents for every domain member.
Safety: it changes only the local Windows Time configuration of this member, after exporting the W32Time registry key; it refuses on a
domain controller and when Group Policy sets the time source (then fix the GPO). It never sets the clock by hand.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: reg import ..."): it puts the saved time settings back.
#>
[CmdletBinding()]
param(
    # Folder for the export of the W32Time registry key (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-45-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # How long to wait for the first synchronisation with a domain controller, in seconds.
    [int]$TimeoutSeconds = 60
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# 1. Precheck (read-only).
$cs = Get-CimInstance Win32_ComputerSystem
$role = $cs.DomainRole
if ($role -ge 4) { Exit-Result 1 'Result: not fixed - this computer is a domain controller; this script is for members only (the DC time hierarchy has its own steps). Nothing was changed.' }
if ($role -notin 1, 3) { Exit-Result 1 'Result: not fixed - this computer is not a domain member. Nothing was changed.' }
$pol = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\W32Time\Parameters' -ErrorAction SilentlyContinue
if ($pol -and $pol.Type) { Exit-Result 1 ('Result: not fixed - Group Policy sets the time source of this computer (Type={0}, NtpServer={1}); change the GPO (gpresult /h shows which one). Nothing was changed.' -f $pol.Type, $pol.NtpServer) }
$par = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters'
# The domain controllers of this computer's domain, from their DNS locator records (no directory sign-in needed).
$dcs = @(Resolve-DnsName -Name ('_ldap._tcp.dc._msdcs.{0}' -f $cs.Domain) -Type SRV -DnsOnly -ErrorAction Stop | Where-Object { $_.Type -eq 'SRV' } | ForEach-Object { ([string]$_.NameTarget).TrimEnd('.').ToLowerInvariant() } | Sort-Object -Unique)
if ($dcs.Count -eq 0) { Exit-Result 1 ('Result: not fixed - no domain controller of {0} found in DNS. Nothing was changed.' -f $cs.Domain) }
function Get-Source { ([string](& w32tm.exe /query /source)).Trim() }
$src = Get-Source
$srcHost = ($src -split ',')[0].Trim().ToLowerInvariant()
$fromDc = ($dcs -contains $srcHost) -or (@($dcs | Where-Object { $_.Split('.')[0] -eq $srcHost }).Count -gt 0)
Write-Output ('Before: Type={0}; NtpServer={1}; source now: {2} (a domain controller of this domain: {3})' -f $par.Type, $par.NtpServer, $src, $fromDc)
if ($par.Type -eq 'NT5DS' -and $fromDc) { Exit-Result 0 'Result: nothing to do - this member follows the domain hierarchy.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$file = Join-Path $BackupPath 'W32Time-before.reg'
& reg.exe export 'HKLM\SYSTEM\CurrentControlSet\Services\W32Time' $file /y | Out-Null
if (-not (Test-Path -LiteralPath $file)) { Exit-Result 1 'Result: not fixed - the registry export failed. Nothing was changed.' }
Write-Output ('Backup: {0}' -f $file)
$undo = 'Undo: reg import "{0}"; w32tm /config /update; w32tm /resync' -f $file
# 3. Change.
$changed = $true
& w32tm.exe /config /syncfromflags:DOMHIER /update | Out-Null
& w32tm.exe /resync /rediscover | Out-Null
# 4. Verify.
$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
do {
    Start-Sleep -Seconds 3
    $src = Get-Source; $srcHost = ($src -split ',')[0].Trim().ToLowerInvariant()
    $fromDc = ($dcs -contains $srcHost) -or (@($dcs | Where-Object { $_.Split('.')[0] -eq $srcHost }).Count -gt 0)
} until ($fromDc -or (Get-Date) -gt $deadline)
$type = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters').Type
Write-Output ('After: Type={0}; source now: {1}' -f $type, $src)
if ($type -ne 'NT5DS' -or -not $fromDc) { Exit-Result 2 ('Result: stopped partway - the member does not take its time from a domain controller yet (check that UDP 123 to the domain controllers is open: w32tm /stripchart /computer:<DC> /samples:3). The state before the change is in {0}.' -f $BackupPath) }
$off = @(& w32tm.exe /stripchart /computer:$srcHost /samples:1 /dataonly 2>$null | Where-Object { $_ -match ',\s*[+-]' } | Select-Object -Last 1)
if ($off.Count) { Write-Output ('Offset to {0}: {1}' -f $srcHost, ($off[0] -split ',')[1].Trim()) }
Exit-Result 0 ('Result: fixed - this member takes its time from the domain controller {0}.' -f $srcHost)
```

## Candidates (not proven; do not present as proven)

- RP-27 `Fix-LocalPkiStores.ps1` (FIX-4, **disproven** 2026-12-01): "run certutil -pulse to copy what AD publishes into this computer's Root, CA and NTAuth stores" for `LOCAL_STORE_MISSING`. In the lab a certificate removed from the computer's Enterprise NTAuth store did not come back after three pulses (20 seconds each): Windows downloads the enterprise stores only when the AD object changed. The draft is kept privately; the topic stays "nothing yet" (FIX-MODE section 11).
- `Fix-OcspSigningCert.ps1` (FIX-2): makes the Online Responder enroll a new signing certificate for one revocation configuration (restart of the service with automatic enrollment allowed). Not proven: the fault could not be injected in FIX-2 (the signing certificate is not in a computer store).

Root causes below were established by read-only investigation on 2026-11-29 (`docs/SCENARIOS.md` §2). The fixes are **planned**, not run.

| Scenario | Fault | Planned fix | Why it is still a candidate |
|---|---|---|---|
| S-03 | AIA and CDP over LDAP only | Web publication point, HTTP entries on both CAs, restarts, new CRLs | Not run (not approved in Batch 1A). A design change. |
| S-04 | Online Responder installed, never configured | Remove the role, or configure it fully | Not run. Owner's choice. |
| S-05 | HTTPS binding names a certificate that is not in the store | Remove the binding and unneeded web roles, or bind a new certificate | Not run (not approved in Batch 1A). Owner's choice. |

## History: the first hand-run records (2026-11-29 and 2026-11-30)

**This section is history, not current advice.** The symptoms and the product behaviour described here are those of the build of that day;
many are no longer true. For the current text of RP-01 to RP-05 use "Tested fix scripts" above.

Lab Batch 1A, 2026-11-29 local time (00:39 to 00:49 UTC on 2026-11-30), approved by the owner; product commit `bf1879c`. The "inject" of
each was the real fault found in the lab. NIGHT-1 re-injected each one and ran the full cycle (dates in each entry).

### History of RP-01: Start Certificate Services on the issuing CA (S-01)
- Status:            Proven in the lab on 2026-11-30 (scenario S-01, session NIGHT-1, product commit `9d68b28`): re-inject, detect (both accounts), fix by the tested script, verify, rollback, restore check. First fix and verify 2026-11-29 (`bf1879c`).
- Symptom:           The product cannot read the CA (today it says "the CA host turned down this account", `PERMISSION_DENIED`, also for an
                     administrator: product defect PD-1); NDES answers HTTP 500 to GetCACaps and GetCACert (`SERVICE_FAILING`); the CA's delta
                     CRL is past its next-publish time (Timeline only, PD-4). `certutil -ping` fails at once for every account.
- Cause:             The service `CertSvc` on the CA host is stopped. In the lab it stopped itself at boot with `0x80092013`: the directory was
                     not ready, and the CA certificate's revocation can only be checked over LDAP. Service recovery does not cover a failed start.
- How to confirm:    (check) on `sub-ca01`: `sc.exe query CertSvc` shows `STOPPED`, `SERVICE_EXIT_CODE 0x80092013`. (check) Application log,
                     source CertificationAuthority: events 91, 94, 48, 100 at the stop. (check) `certutil -config "sub-ca01\Example-Sub-CA" -ping`
                     fails as an administrator too, which rules out a permission.
- Exact fix steps:   0. (backup, read-only) save `sc.exe query`, `sc.exe qc` and `sc.exe qfailure` of `CertSvc`; export the CA's configuration key;
                     export the CA's CDP object from AD. 1. (change) on `sub-ca01`: `Start-Service CertSvc`. Starts the service; no setting changes.
                     2. (check) after 20 seconds: `Get-Service CertSvc` is Running, event 26 is logged. 3. (change, only if the base CRL should
                     also be new; the CA publishes the overdue delta CRL by itself) on `sub-ca01`: `certutil -CRL`.
- Rights needed:     Local Administrators on the CA host (start rights on the service are enough for step 1).
- Risk and impact:   Low. No restart (the service is not running). Enrollment and revocation start working again. Safe during working hours.
- Verify:            `certutil -ping` answers; the CDP object in AD holds a delta CRL with a higher number and a future next update (in the lab
                     16 seconds after the start); NDES answers GetCACaps and GetCACert with 200 without any change on the NDES host; product run:
                     the CA is read by both accounts, the NDES failure is gone.
- Rollback:          `Stop-Service CertSvc` on the CA host; restore check: `certutil -ping` fails and the product's CA read fails as before. CRL
                     numbers that moved on are not put back. **Untested.**
- Proven in lab:     inject: real fault (stopped since the lab's cold start) · detect 2026-11-29 (wrongly described, PD-1, PD-3, PD-4) · fix
                     2026-11-29 · verify 2026-11-29 · rollback: not run · by an approved session as `CORP\pki-admin` · on `sub-ca01`, `ndes01`, `dc01`
- Sources:           S03, S17
- Notes:             One start cleared three faults. NDES needed no application pool recycle. The CA published only the overdue delta CRL by
                     itself; the base CRL was not due and stayed, so "publish a new CRL now" is its own step. Hardening applied with it: RP-01b.

### History of RP-01b: Delayed automatic start for Certificate Services on the issuing CA (S-01, hardening)
- Status:            Applied on 2026-11-29; the setting is verified, **the effect is not** (it shows only at the next cold start of the lab).
- Symptom / Cause:   As RP-01: at a cold start the CA service starts before the directory answers and stops itself.
- Exact fix steps:   (change) on `sub-ca01`: `sc.exe config CertSvc start= delayed-auto`. (check) `sc.exe qc CertSvc` shows `AUTO_START (DELAYED)`.
- Rights needed:     Local Administrators on the CA host. Risk: Low; no restart; the CA comes up about two minutes later after a boot.
- Rollback:          `sc.exe config CertSvc start= auto`. **Untested.**
- Notes:             A stop-gap. The real repair is an HTTP CDP in the CA's own certificate (S-03, then a renewal, S-90).

### History of RP-02: Create the reverse lookup zone and the PTR records of the PKI hosts (S-07)
- Status:            Proven in the lab on 2026-11-30 (scenario S-07, session NIGHT-1, product commit `9d68b28`): re-inject, detect (both accounts), fix by the tested script, verify, rollback, restore check. First fix and verify 2026-11-29 (`bf1879c`).
- Symptom:           One Information finding per host: "No reverse DNS (PTR) record for <host> (<address>)" (`NOT_CONFIGURED`). Five in the lab.
- Cause:             The DNS server has no reverse lookup zone for the server subnet (the product does not say this: PD-7).
- How to confirm:    (check) on `dc01`: `Get-DnsServerZone` lists no reverse zone for the subnet. (check) `Resolve-DnsName <address> -Type PTR -DnsOnly` fails.
- Exact fix steps:   0. (backup, read-only) save the zone list. 1. (change) on `dc01`: `Add-DnsServerPrimaryZone -NetworkId '<subnet>/24'
                     -ReplicationScope Forest -DynamicUpdate Secure`. 2. (change) per host: `Add-DnsServerResourceRecordPtr -ZoneName
                     '<reverse zone>' -Name '<last octet>' -PtrDomainName '<host>.corp.example.test'`.
- Rights needed:     DNS administrator (in the lab: Domain Admins).
- Risk and impact:   Low. Additive. No restart. Safe during working hours.
- Verify:            `Resolve-DnsName <address> -Type PTR -DnsOnly` answers the host name for each address (clear the client's DNS cache first);
                     product run: the five findings are gone for both accounts.
- Rollback:          `Remove-DnsServerZone -Name '<reverse zone>' -Force` on `dc01`; restore check: the five findings are back. **Untested.**
- Proven in lab:     inject: real fault · detect 2026-11-29 · fix 2026-11-29 · verify 2026-11-29 · rollback: not run · `CORP\pki-admin` · on `dc01`
- Sources:           none yet (standard DNS server administration)
- Notes:             One zone cleared five findings. Guided only in Fix mode version 1 (DNS, OD-6).

### History of RP-03: Add the DNS alias that a certificate names (S-08)
- Status:            Proven in the lab on 2026-11-30 (scenario S-08, session NIGHT-1, product commit `9d68b28`): re-inject, detect (both accounts), fix by the tested script, verify, rollback, restore check. First fix and verify 2026-11-29 (`bf1879c`).
- Symptom:           Warning `DNS_FAIL`: a certificate in the computer store names `app.corp.example.test` in its Subject Alternative Name, but
                     the name has no DNS record; plus an identity note for the name.
- Cause:             The alias was put into the certificate request and never created in DNS.
- How to confirm:    (check) on `dc01`: `Get-DnsServerResourceRecord -ZoneName 'corp.example.test' -Name 'app'` finds nothing. (check) the owner
                     confirms the alias is wanted (the other valid repair is a certificate without it, which needs a new key: by hand).
- Exact fix steps:   0. (backup, read-only) record that no such record exists. 1. (change) on `dc01`: `Add-DnsServerResourceRecordCName -ZoneName
                     'corp.example.test' -Name 'app' -HostNameAlias 'web01.corp.example.test'`.
- Rights needed:     DNS administrator.
- Risk and impact:   Low. Additive. No restart. Clients may hold the "no such name" answer for a few minutes.
- Verify:            `Resolve-DnsName app.corp.example.test -DnsOnly` answers the alias and the host's address; product run: the warning and the
                     note are gone, new Pass "Every DNS name in the certificate ... resolves", for both accounts.
- Rollback:          `Remove-DnsServerResourceRecord -ZoneName 'corp.example.test' -Name 'app' -RRType CName -Force`; restore check: the warning
                     is back. **Untested.**
- Proven in lab:     inject: real fault · detect 2026-11-29 · fix 2026-11-29 · verify 2026-11-29 · rollback: not run · `CORP\pki-admin` · on `dc01`
- Sources:           none yet (standard DNS server administration)
- Notes:             A decision, not only a repair: adding the alias makes the name reachable. Guided only in Fix mode version 1 (OD-6).

### History of RP-04: Remove a leftover CA certificate of an earlier installation from NTAuth (S-06)
- Status:            Proven in the lab on 2026-11-30 (scenario S-06, session NIGHT-1, product commit `9d68b28`): re-inject, detect (both accounts), fix by the tested script, verify, rollback, restore check. First fix and verify 2026-11-29 (`bf1879c`).
- Symptom:           Warning `CONFIG_MISMATCH`: "A generation of Example-Sub-CA (valid to ...) is in NTAuth but not in the AIA container."
- Cause:             The CA was removed and installed again with the same name and a new key; AIA was cleaned, NTAuth was not.
- How to confirm:    (check) the CA is running and its own certificate (the file in its `CertEnroll` folder, or the CA's certificate list) is a
                     different certificate. (check) list NTAuth: thumbprint, subject, validity, serial number of every value. (check) nobody still
                     uses certificates of the old key (the product cannot know this: the PKI owner decides).
- Exact fix steps:   0. (backup, read-only) `ldifde -f ntauth-before.ldf -d "CN=NTAuthCertificates,CN=Public Key Services,CN=Services,
                     CN=Configuration,DC=corp,DC=example,DC=test" -p base`, and save every value as a `.cer` file named by its thumbprint; read
                     each file back. 1. (change) with `System.DirectoryServices`: bind to the NTAuth object, find the **one** value whose
                     thumbprint is the leftover's, remove that value, `CommitChanges()`. Stop if not exactly one value matches.
- Rights needed:     Enterprise Admins (write on the NTAuth object).
- Risk and impact:   Medium to High: a forest-wide trust object. Removing the wrong value breaks certificate sign-in. No restart; computers
                     pick it up at their next policy refresh.
- Verify:            Bind again and list the values: the current CA certificate and the root are still there, the leftover is not; product
                     run: the warning is gone, new Pass "Every CA certificate in NTAuth that has not expired (2) is also in AIA", one generation
                     of the CA is listed, for both accounts.
- Rollback:          `certutil -dspublish -f ntauth-<thumbprint>.cer NTAuthCA` with the saved file; restore check: three values, the warning is
                     back. **Untested.**
- Proven in lab:     inject: real fault (leftover of a reinstall) · detect 2026-11-29 · fix 2026-11-29 · verify 2026-11-29 · rollback: not run ·
                     `CORP\pki-admin` (Enterprise Admins) · AD through `dc01`
- Sources:           S24, S41
- Notes:             Script trap met in the lab: in PowerShell a single matching value (a byte array) is unwrapped, so "count the matches" counted
                     its bytes and the guard stopped the script before any change. Count values one by one. Before the removal, once the CA
                     could be read, the product called this certificate "Unknown" instead of "Historical" and added a second warning (PD-10).

### History of RP-05: Put the "Certificate Service DCOM Access" entry back into the machine-wide DCOM limits of a CA host (S-02)
- Status:            Proven in the lab on 2026-11-30 (scenario S-02, session NIGHT-1, product commit `9d68b28`): re-inject, detect (both accounts), fix by the tested script, verify, rollback, restore check. First fix and verify 2026-11-29 (`bf1879c`).
- Symptom:           A normal user cannot read the CA: `PERMISSION_DENIED` ("the CA host turned down this account"); `certutil -ping` fails for
                     the user and works for an administrator. Enrollment by non-administrators fails in the same way.
- Cause:             The machine-wide limits `MachineAccessRestriction` and `MachineLaunchRestriction` (`HKLM\SOFTWARE\Microsoft\Ole`) have no
                     entry for the group "Certificate Service DCOM Access" (S-1-5-32-574), **and** the CA's `SetupStatus` still carries
                     `SETUP_DCOM_SECURITY_UPDATED_FLAG` (0x2000), so the CA service believes the entries exist and never writes them again.
                     The group and its members (Authenticated Users) were correct all the time.
- How to confirm:    (check) read both values as SDDL on the CA host and on a healthy CA host: the healthy one has `(A;;CCDCLC;;;CD)` in the
                     access limit and `(A;;CCSWRP;;;CD)` in the launch limit; the faulty one has neither. (check) `SetupStatus` under the CA's
                     configuration key has the 0x2000 bit set. (check) the group contains Authenticated Users (rules out the group cause).
- Exact fix steps:   0. (backup) on the CA host: `reg export "HKLM\SOFTWARE\Microsoft\Ole" <file>` and export the CA's configuration key; copy
                     both off the host; read them back. 1. (change) on `root-ca01`: `certutil -setreg SetupStatus -SETUP_DCOM_SECURITY_UPDATED_FLAG`
                     (clears the one bit: 0x6003 became 0x4003). 2. (change) on `root-ca01`: `Restart-Service CertSvc`. At start the CA writes both
                     entries and sets the bit again. Never write the two binary values by hand.
- Rights needed:     Local Administrators on the CA host.
- Risk and impact:   High (machine-wide COM security on a CA host). The CA service restarts: enrollment and CRL signing pause for seconds. No
                     host restart. Do it in a change window; keep a checkpoint or system backup.
- Verify:            (check) both limits now carry the group's entries, equal to the healthy host; `SetupStatus` is 0x6003 again. The normal
                     user's product run, started one minute after the restart, reads the CA: `PERMISSION_DENIED` is gone and the CA's
                     templates, Enrollment Services object and own CRLs are checked (6 more Pass). Administrator run unchanged.
- Rollback:          On the CA host `reg import <saved Ole file>`, then restart `CertSvc`; restore check: the normal user is refused again. The
                     flag stays set after the import, which is the faulty state. **Untested.**
- Proven in lab:     inject: real fault (cause of the loss unknown; both CA hosts were upgraded in place) · detect 2026-11-29 (first cause wrong,
                     PD-2) · fix 2026-11-29 · verify 2026-11-29 · rollback: not run · `CORP\pki-admin` · on `root-ca01`; reference `sub-ca01`
- Sources:           S17; lab result (a Microsoft source for the setup flag is still to be added to `docs/KNOWLEDGE-SOURCES.md`)
- Notes:             The flag method was enough: no Component Services dialog, no second restart, no host restart. The CA configuration holds
                     two values named `SetupStatus` (one per CA, one for the service); the flag is in the service-level one. The product's
                     advice names neither the flag nor this repair (PD-12).
