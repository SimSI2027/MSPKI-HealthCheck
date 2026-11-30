# "Copy fix script" catalog: the CA host (service, auditing, CA flags and security). DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-05). Read with Import-PowerShellDataFile by
# src/Model/FixScripts.ps1; the product never runs a Script value (hard rule 1): it is shown and copied, and the user reviews and runs it.
# Copied from docs/REMEDIATION-PLAYBOOK.md ("Tested fix scripts", each proven in the lab by inject, fix, verify and rollback); the
# scripts are not rewritten. Generic names only. An empty field is one the playbook does not have (listed in docs/PROGRESS.md, FIX-3).
# AppliesTo: the findings the playbook entry names (status code, diagnosis topic, finding category, message); empty when that is not clear.
@{
    Entries = @(
        @{
            Id             = 'RP-01'
            Title          = 'Start Certificate Services on the issuing CA'
            ScriptName     = 'Fix-CaServiceStopped.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'SERVICE_STOPPED'; Topic = 'CA_SERVICE_STOPPED' }
            )
            WhyItHappens   = 'the CA service (CertSvc) is not running. It stopped by hand, crashed, or failed at boot (for example with 0x80092013 when the revocation of its own CA certificate could not be checked because the directory was not ready). Service recovery actions do not cover a failed start, so it stays stopped. While it is down the CA issues nothing and publishes no CRL.'
            WhyTheFixWorks = 'starting the service needs no configuration change; at start the CA publishes any overdue CRL by itself.'
            RightsNeeded   = 'On the CA host, elevated, local administrator.'
            WhereToRun     = 'Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.'
            Parameters     = @(
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''CaServiceFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = '`certutil -ping` answers; the CDP object in AD holds a delta CRL with a higher number and a future next update (in the lab 16 seconds after the start); NDES answers GetCACaps and GetCACert with 200 without any change on the NDES host; product run: the CA is read by both accounts, the NDES failure is gone.'
            HowToUndo      = 'Stop-Service CertSvc (puts back the stopped state; only for a test).'
            RiskLevel      = 'Low'
            RestartImpact  = 'No restart (the service is not running).'
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: Certificate Services is stopped on a CA host (scenario S-01, playbook RP-01).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.

Why the fault happens: the CA service (CertSvc) is not running. It stopped by hand, crashed, or failed at boot (for example with
0x80092013 when the revocation of its own CA certificate could not be checked because the directory was not ready). Service recovery
actions do not cover a failed start, so it stays stopped. While it is down the CA issues nothing and publishes no CRL.
Why the fix works: starting the service needs no configuration change; at start the CA publishes any overdue CRL by itself.
Undo: Stop-Service CertSvc (puts back the stopped state; only for a test).
#>
[CmdletBinding()]
param([string]$BackupFolder = (Join-Path $env:TEMP ('CaServiceFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
# 1. Precheck (read-only): stop without change when the fault is not present.
$svc = Get-Service -Name CertSvc
if ($svc.Status -eq 'Running') { Write-Output 'CertSvc is already running: nothing to do.'; return }
# 2. Backup (read-only copy of the service state and settings).
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
sc.exe query CertSvc | Out-File (Join-Path $BackupFolder 'certsvc-query.txt')
sc.exe qc CertSvc | Out-File (Join-Path $BackupFolder 'certsvc-config.txt')
sc.exe qfailure CertSvc | Out-File (Join-Path $BackupFolder 'certsvc-failure.txt')
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change: start the service.
Start-Service -Name CertSvc
# 4. Verify: running, and the CA answers on its request interface.
$deadline = (Get-Date).AddSeconds(60)
do { Start-Sleep -Seconds 2; $svc = Get-Service -Name CertSvc } while ($svc.Status -ne 'Running' -and (Get-Date) -lt $deadline)
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$ping = certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $ca) -ping 2>&1
Write-Output ('CertSvc: {0}' -f $svc.Status)
Write-Output (@($ping) -join ' | ')
if ($svc.Status -ne 'Running') { throw 'CertSvc did not reach Running: see the Application log (source CertificationAuthority).' }
'@
        },
        @{
            Id             = 'RP-05'
            Title          = 'Put the "Certificate Service DCOM Access" entry back into the machine-wide DCOM limits of a CA host'
            ScriptName     = 'Fix-CaDcomLimits.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'PERMISSION_DENIED'; Topic = 'RPC_ACCESS_DENIED' }
            )
            WhyItHappens   = 'AD CS setup writes that group (S-1-5-32-574) into the machine-wide limits (HKLM\SOFTWARE\Microsoft\Ole, MachineAccessRestriction and MachineLaunchRestriction) once, and records that in the CA''s SetupStatus flag SETUP_DCOM_SECURITY_UPDATED_FLAG. If the limits are later replaced (an in-place upgrade, a policy, a hand edit), the flag stays set and the CA never writes them again.'
            WhyTheFixWorks = 'clearing the flag makes the CA service write its DCOM security again at the next start; the restart applies it.'
            RightsNeeded   = 'On the CA host, elevated, local administrator. Restarts Certificate Services.'
            WhereToRun     = 'Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.'
            Parameters     = @(
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''CaDcomFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = '(check) both limits now carry the group''s entries, equal to the healthy host; `SetupStatus` is 0x6003 again. The normal user''s product run, started one minute after the restart, reads the CA: `PERMISSION_DENIED` is gone and the CA''s templates, Enrollment Services object and own CRLs are checked (6 more Pass). Administrator run unchanged.'
            HowToUndo      = 'import the backup of HKLM\SOFTWARE\Microsoft\Ole written in step 2 (reg import) and restart CertSvc; only for a test.'
            RiskLevel      = 'High (machine-wide COM security on a CA host)'
            RestartImpact  = 'The CA service restarts: enrollment and CRL signing pause for seconds. No host restart.'
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: the machine-wide DCOM limits of a CA host lack the "Certificate Service DCOM Access" entries, so normal users are refused
(0x80070005 / "RPC server unavailable" for non-administrators) while administrators can read the CA (scenario S-02, playbook RP-05).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator. Restarts Certificate Services (a few seconds).

Why the fault happens: AD CS setup writes that group (S-1-5-32-574) into the machine-wide limits (HKLM\SOFTWARE\Microsoft\Ole,
MachineAccessRestriction and MachineLaunchRestriction) once, and records that in the CA's SetupStatus flag
SETUP_DCOM_SECURITY_UPDATED_FLAG. If the limits are later replaced (an in-place upgrade, a policy, a hand edit), the flag stays set and
the CA never writes them again.
Why the fix works: clearing the flag makes the CA service write its DCOM security again at the next start; the restart applies it.
Undo: import the backup of HKLM\SOFTWARE\Microsoft\Ole written in step 2 (reg import) and restart CertSvc; only for a test.
#>
[CmdletBinding()]
param([string]$BackupFolder = (Join-Path $env:TEMP ('CaDcomFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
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
# 1. Precheck (read-only): the group exists and holds Authenticated Users; the limits lack its entry.
$before = Test-LimitEntry
if ($before.MachineAccessRestriction -and $before.MachineLaunchRestriction) { Write-Output 'Both machine-wide limits already carry the Certificate Service DCOM Access entry: nothing to do.'; return }
$members = net localgroup 'Certificate Service DCOM Access' 2>&1
Write-Output ('Group members: {0}' -f ((@($members) | Select-Object -Skip 6 | Where-Object { $_ -and $_ -notlike 'The command*' }) -join ', '))
# 2. Backup: the Ole key and the CA configuration key.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
reg.exe export 'HKLM\SOFTWARE\Microsoft\Ole' (Join-Path $BackupFolder 'ole-before.reg') /y | Out-Null
reg.exe export 'HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration' (Join-Path $BackupFolder 'certsvc-config-before.reg') /y | Out-Null
if (-not (Test-Path (Join-Path $BackupFolder 'ole-before.reg'))) { throw 'Backup not written: stopping before any change.' }
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change: clear the setup flag, then restart the CA service so that it writes its DCOM security again.
certutil -setreg SetupStatus -SETUP_DCOM_SECURITY_UPDATED_FLAG | Out-Null
Restart-Service -Name CertSvc
Start-Sleep -Seconds 10
# 4. Verify: both limits now carry the entry; the flag is set again by the CA; the service runs.
$after = Test-LimitEntry
Write-Output ('MachineAccessRestriction has the entry: {0}; MachineLaunchRestriction has the entry: {1}' -f $after.MachineAccessRestriction, $after.MachineLaunchRestriction)
Write-Output ('SetupStatus: 0x{0:x}; CertSvc: {1}' -f (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').SetupStatus, (Get-Service CertSvc).Status)
if (-not ($after.MachineAccessRestriction -and $after.MachineLaunchRestriction)) { throw 'The entries were not written: restore the backup (reg import) and use Component Services > My Computer > COM Security > Edit Limits instead.' }
'@
        },
        @{
            Id             = 'RP-06'
            Title          = 'CA auditing off'
            ScriptName     = 'Fix-CaAuditing.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'NOT_CONFIGURED'; Topic = 'CA_AUDIT_OFF' }
            )
            WhyItHappens   = 'AD CS setup leaves auditing off. Two switches are needed: the CA decides what to audit (AuditFilter, 127 = all seven event groups: start/stop, backup/restore, certificate requests, revocation and CRLs, CA security, key archival, CA configuration), and Windows decides whether the Security log records it (the Object Access subcategory "Certification Services"). Either one off = no events.'
            WhyTheFixWorks = 'both switches on, then a service restart so the CA reads its filter.'
            RightsNeeded   = 'On the CA host, elevated, local administrator. Restarts Certificate Services.'
            WhereToRun     = 'Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.'
            Parameters     = @(
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''CaAuditFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = ''
            HowToUndo      = 'certutil -setreg CA\AuditFilter <the old value from the backup> (or delete the value), auditpol to the old setting, restart CertSvc.'
            RiskLevel      = ''
            RestartImpact  = 'Restarts Certificate Services.'
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: Certificate Services does not audit (the CA's AuditFilter is 0 or missing, or the "Certification Services" audit subcategory is off).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator. Restarts Certificate Services (a few seconds).

Why the fault happens: AD CS setup leaves auditing off. Two switches are needed: the CA decides what to audit (AuditFilter, 127 = all seven
event groups: start/stop, backup/restore, certificate requests, revocation and CRLs, CA security, key archival, CA configuration), and
Windows decides whether the Security log records it (the Object Access subcategory "Certification Services"). Either one off = no events.
Why the fix works: both switches on, then a service restart so the CA reads its filter.
Undo: certutil -setreg CA\AuditFilter <the old value from the backup> (or delete the value), auditpol to the old setting, restart CertSvc.
#>
[CmdletBinding()]
param([string]$BackupFolder = (Join-Path $env:TEMP ('CaAuditFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$key = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}' -f $ca
# 1. Precheck (read-only).
$filter = (Get-ItemProperty $key).AuditFilter
$sub = (auditpol /get /subcategory:"Certification Services" /r | ConvertFrom-Csv | Select-Object -First 1).'Inclusion Setting'
Write-Output ('Before: AuditFilter = {0}; audit subcategory = {1}' -f $(if ($null -eq $filter) { '(not set)' } else { $filter }), $sub)
if ($filter -eq 127 -and $sub -eq 'Success and Failure') { Write-Output 'Auditing is already complete: nothing to do.'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
('AuditFilter={0}' -f $(if ($null -eq $filter) { 'absent' } else { $filter })) | Out-File (Join-Path $BackupFolder 'auditfilter-before.txt')
$bp = Join-Path $BackupFolder 'auditpol-before.csv'
auditpol /backup "/file:$bp" | Out-Null
if (-not (Test-Path (Join-Path $BackupFolder 'auditpol-before.csv'))) { throw 'Backup not written: stopping before any change.' }
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change.
certutil -setreg CA\AuditFilter 127 | Out-Null
auditpol /set /subcategory:"Certification Services" /success:enable /failure:enable | Out-Null
Restart-Service -Name CertSvc
Start-Sleep -Seconds 5
# 4. Verify.
$f2 = (Get-ItemProperty $key).AuditFilter
$s2 = (auditpol /get /subcategory:"Certification Services" /r | ConvertFrom-Csv | Select-Object -First 1).'Inclusion Setting'
$ev = Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4880; StartTime = (Get-Date).AddMinutes(-2) } -MaxEvents 1 -ErrorAction SilentlyContinue
Write-Output ('After: AuditFilter = {0}; audit subcategory = {1}; CertSvc {2}; event 4880 (service started) logged: {3}' -f $f2, $s2, (Get-Service CertSvc).Status, [bool]$ev)
if ($f2 -ne 127) { throw 'AuditFilter was not set.' }
'@
        },
        @{
            Id             = 'RP-07'
            Title          = 'ESC6: SAN from request attributes'
            ScriptName     = 'Fix-CaSanAttributeFlag.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC6' }
            )
            WhyItHappens   = 'the flag is set by hand, usually after an old guide for adding names to web server certificates. It turns every template into one where the requester chooses the name. (Microsoft''s May 2022 update makes the CA put the requester''s SID into the certificate, which limits but does not remove the risk.)'
            WhyTheFixWorks = 'clearing the flag makes the CA ignore SAN request attributes; names come only from the template rules again.'
            RightsNeeded   = 'On the CA host, elevated, local and CA administrator. Restarts Certificate Services.'
            WhereToRun     = 'Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator (and CA administrator).'
            Parameters     = @(
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''CaEsc6Fix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = 'flags exactly as before'
            HowToUndo      = 'certutil -setreg policy\EditFlags +EDITF_ATTRIBUTESUBJECTALTNAME2 and restart CertSvc (only for a test).'
            RiskLevel      = ''
            RestartImpact  = 'Restarts Certificate Services.'
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: the CA's policy module has EDITF_ATTRIBUTESUBJECTALTNAME2 set (the "ESC6" pattern): any requester may put a subject alternative name
into the request ATTRIBUTES (san:upn=...) for any template the CA issues, and the CA writes it into the certificate.
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator (and CA administrator). Restarts Certificate Services.

Why the fault happens: the flag is set by hand, usually after an old guide for adding names to web server certificates. It turns every
template into one where the requester chooses the name. (Microsoft's May 2022 update makes the CA put the requester's SID into the
certificate, which limits but does not remove the risk.)
Why the fix works: clearing the flag makes the CA ignore SAN request attributes; names come only from the template rules again.
Undo: certutil -setreg policy\EditFlags +EDITF_ATTRIBUTESUBJECTALTNAME2 and restart CertSvc (only for a test).
#>
[CmdletBinding()]
param([string]$BackupFolder = (Join-Path $env:TEMP ('CaEsc6Fix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$flag = 0x40000
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$pk = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}\PolicyModules\CertificateAuthority_MicrosoftDefault.Policy' -f $ca
# 1. Precheck (read-only).
$ef = [int64](Get-ItemProperty $pk).EditFlags
Write-Output ('Before: EditFlags 0x{0:x}; EDITF_ATTRIBUTESUBJECTALTNAME2 set: {1}' -f $ef, (($ef -band $flag) -ne 0))
if (($ef -band $flag) -eq 0) { Write-Output 'The flag is not set: nothing to do.'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$pkReg = $pk -replace '^HKLM:\\', 'HKLM\'
reg.exe export $pkReg (Join-Path $BackupFolder 'policy-before.reg') /y | Out-Null
if (-not (Test-Path (Join-Path $BackupFolder 'policy-before.reg'))) { throw 'Backup not written: stopping before any change.' }
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change.
certutil -setreg policy\EditFlags -EDITF_ATTRIBUTESUBJECTALTNAME2 | Out-Null
Restart-Service -Name CertSvc
Start-Sleep -Seconds 5
# 4. Verify.
$ef2 = [int64](Get-ItemProperty $pk).EditFlags
Write-Output ('After: EditFlags 0x{0:x}; flag set: {1}; CertSvc {2}' -f $ef2, (($ef2 -band $flag) -ne 0), (Get-Service CertSvc).Status)
if (($ef2 -band $flag) -ne 0) { throw 'The flag is still set.' }
'@
        },
        @{
            Id             = 'RP-08'
            Title          = 'ESC11: encrypted requests not enforced'
            ScriptName     = 'Fix-CaRequestEncryption.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC11' }
            )
            WhyItHappens   = 'the flag is cleared by hand for very old clients (Windows XP/2003) that cannot encrypt, or a CA was installed before the default changed and never updated.'
            WhyTheFixWorks = 'with the flag set the CA refuses requests that are not encrypted, which a relayed NTLM session cannot provide.'
            RightsNeeded   = 'On the CA host, elevated, local and CA administrator. Restarts Certificate Services.'
            WhereToRun     = 'Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.'
            Parameters     = @(
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''CaEsc11Fix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = ''
            HowToUndo      = 'certutil -setreg CA\InterfaceFlags -IF_ENFORCEENCRYPTICERTREQUEST and restart CertSvc (only for a test).'
            RiskLevel      = ''
            RestartImpact  = 'Restarts Certificate Services.'
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: the CA does not require encrypted (packet privacy) RPC for certificate requests: IF_ENFORCEENCRYPTICERTREQUEST (0x200) is clear in
the CA's InterfaceFlags (the "ESC11" pattern): requests over plain RPC can be relayed (NTLM relay to the ICertPassage interface).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator. Restarts Certificate Services.

Why the fault happens: the flag is cleared by hand for very old clients (Windows XP/2003) that cannot encrypt, or a CA was installed before
the default changed and never updated.
Why the fix works: with the flag set the CA refuses requests that are not encrypted, which a relayed NTLM session cannot provide.
Undo: certutil -setreg CA\InterfaceFlags -IF_ENFORCEENCRYPTICERTREQUEST and restart CertSvc (only for a test).
#>
[CmdletBinding()]
param([string]$BackupFolder = (Join-Path $env:TEMP ('CaEsc11Fix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$flag = 0x200
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$k = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}' -f $ca
# 1. Precheck (read-only).
$f = [int64](Get-ItemProperty $k).InterfaceFlags
Write-Output ('Before: InterfaceFlags 0x{0:x}; IF_ENFORCEENCRYPTICERTREQUEST set: {1}' -f $f, (($f -band $flag) -ne 0))
if (($f -band $flag) -ne 0) { Write-Output 'Encryption is already enforced: nothing to do.'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
('InterfaceFlags=0x{0:x}' -f $f) | Out-File (Join-Path $BackupFolder 'interfaceflags-before.txt')
if (-not (Test-Path (Join-Path $BackupFolder 'interfaceflags-before.txt'))) { throw 'Backup not written: stopping before any change.' }
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change.
certutil -setreg CA\InterfaceFlags +IF_ENFORCEENCRYPTICERTREQUEST | Out-Null
Restart-Service -Name CertSvc
Start-Sleep -Seconds 5
# 4. Verify.
$f2 = [int64](Get-ItemProperty $k).InterfaceFlags
Write-Output ('After: InterfaceFlags 0x{0:x}; enforced: {1}; CertSvc {2}' -f $f2, (($f2 -band $flag) -ne 0), (Get-Service CertSvc).Status)
if (($f2 -band $flag) -eq 0) { throw 'The flag is still clear.' }
'@
        },
        @{
            Id             = 'RP-09'
            Title          = 'ESC7: an unwanted CA manager'
            ScriptName     = 'Fix-CaSecurityEntry.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC7' }
            )
            WhyItHappens   = 'CA roles are granted to a project group or a helpdesk group and never removed, or a broad group got the right by mistake.'
            WhyTheFixWorks = 'removing that principal''s Allow entries from the CA security leaves the CA''s other administrators untouched; the CA reads its security at start.'
            RightsNeeded   = 'On the CA host, elevated, local and CA administrator. `-Sid` of the principal to remove. Restarts Certificate Services.'
            WhereToRun     = 'Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator (and CA administrator).'
            Parameters     = @(
                @{ Name = 'Sid'; Required = $true; Default = ''; Description = 'of the principal to remove' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''CaEsc7Fix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = 'security descriptor exactly as before'
            HowToUndo      = 'import the backup of the CA configuration key''s Security value written in step 2 and restart CertSvc (only for a test).'
            RiskLevel      = ''
            RestartImpact  = 'Restarts Certificate Services.'
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: a principal that should not manage the CA holds "Manage CA" or "Issue and Manage Certificates" in the CA's own security (the "ESC7"
pattern): it can change the CA's configuration, approve pending requests or issue failed ones.
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator (and CA administrator). Restarts Certificate Services.

Why the fault happens: CA roles are granted to a project group or a helpdesk group and never removed, or a broad group got the right by mistake.
Why the fix works: removing that principal's Allow entries from the CA security leaves the CA's other administrators untouched; the CA reads
its security at start.
Undo: import the backup of the CA configuration key's Security value written in step 2 and restart CertSvc (only for a test).
#>
[CmdletBinding()]
param([Parameter(Mandatory = $true)][ValidatePattern('^S-1-5-')][string]$Sid,
    [string]$BackupFolder = (Join-Path $env:TEMP ('CaEsc7Fix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$ca = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$k = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}' -f $ca
$names = @{ 1 = 'Manage CA'; 2 = 'Issue and Manage Certificates'; 0x100 = 'Read'; 0x200 = 'Request Certificates' }
function Get-Text($sd) { @($sd.DiscretionaryAcl | ForEach-Object { $r = @($names.Keys | Where-Object { ($_ -band $_.AccessMask) }) ; '{0} {1} mask 0x{2:x}' -f $_.AceType, $_.SecurityIdentifier.Value, $_.AccessMask }) -join '; ' }
# 1. Precheck (read-only).
$bytes = [byte[]](Get-ItemProperty $k).Security
$sd = New-Object System.Security.AccessControl.RawSecurityDescriptor($bytes, 0)
$hits = @($sd.DiscretionaryAcl | Where-Object { $_.SecurityIdentifier.Value -eq $Sid -and $_.AceQualifier -eq 'AccessAllowed' -and (($_.AccessMask -band 3) -ne 0) })
Write-Output ('Before: {0}' -f (Get-Text $sd))
if ($hits.Count -eq 0) { Write-Output ('{0} holds no CA management right: nothing to do.' -f $Sid); return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
[IO.File]::WriteAllBytes((Join-Path $BackupFolder 'ca-security-before.bin'), $bytes)
if (-not (Test-Path (Join-Path $BackupFolder 'ca-security-before.bin'))) { throw 'Backup not written: stopping before any change.' }
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change: remove that principal's Allow entries that grant Manage CA or Issue and Manage Certificates.
for ($i = $sd.DiscretionaryAcl.Count - 1; $i -ge 0; $i--) {
    $a = $sd.DiscretionaryAcl[$i]
    if ($a.SecurityIdentifier.Value -eq $Sid -and $a.AceQualifier -eq 'AccessAllowed' -and (($a.AccessMask -band 3) -ne 0)) { $sd.DiscretionaryAcl.RemoveAce($i) }
}
$out = New-Object byte[] $sd.BinaryLength; $sd.GetBinaryForm($out, 0)
Set-ItemProperty -Path $k -Name Security -Value $out -Type Binary
Restart-Service -Name CertSvc
Start-Sleep -Seconds 5
# 4. Verify.
$sd2 = New-Object System.Security.AccessControl.RawSecurityDescriptor([byte[]](Get-ItemProperty $k).Security, 0)
Write-Output ('After: {0}; CertSvc {1}' -f (Get-Text $sd2), (Get-Service CertSvc).Status)
if (@($sd2.DiscretionaryAcl | Where-Object { $_.SecurityIdentifier.Value -eq $Sid -and (($_.AccessMask -band 3) -ne 0) }).Count -gt 0) { throw 'The entry is still there.' }
'@
        }
    )
}
