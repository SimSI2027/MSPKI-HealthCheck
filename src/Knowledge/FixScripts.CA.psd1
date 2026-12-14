# "Copy fix script" catalog: the CA host (service, auditing, CA flags and security). DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-05). Read with Import-PowerShellDataFile by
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
            Id             = 'RP-01'
            Title          = 'Start Certificate Services on a CA host'
            ScriptName     = 'Fix-CaServiceStopped.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-service-stopped'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'SERVICE_STOPPED'; Topic = 'CA_SERVICE_STOPPED' }
            )
            WhyItHappens   = 'The CA service (CertSvc) is not running. It stopped by hand, crashed, or failed at boot (for example with 0x80092013 when the revocation of its own CA certificate could not be checked because the directory was not ready). Service recovery actions do not cover a failed start, so it stays stopped. While it is down the CA issues nothing and publishes no CRL.'
            WhyTheFixWorks = 'Starting the service needs no configuration change; at start the CA publishes any overdue CRL by itself.'
            Safety         = 'The script changes nothing when the service runs, and it refuses a service that is DISABLED (that is usually on purpose: a retired CA must not come back by mistake). A service that is still starting or stopping gets 60 seconds to settle; otherwise nothing is changed. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the CA host.'
            WhereToRun     = 'On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.'
            HostFrom       = @{ Field = 'Endpoint'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)(?:\\.*)?$' }
            Parameters     = @(
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-01-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the service state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It waits until CertSvc runs and certutil -ping answers (each up to 60 seconds). Then run the health check: the Fail "Certificate Services on the CA host ... is not running" is gone and the CA is read again (in the lab the run equalled the healthy baseline).'
            HowToUndo      = 'Stop-Service CertSvc on the CA host (puts back the stopped state; only for a test).'
            RiskLevel      = 'Low: it starts a service that is set to start automatically and changes no setting; a disabled service is refused.'
            RestartImpact  = 'None: the service was not running; starting it took about 3 seconds in the lab and the CA answered at once.'
            ProvenOn       = '2026-12-07'
            Proof          = @{ Session = 'FIX-11'; Injected = '2026-12-07'; Detected = '2026-12-07'; Fixed = '2026-12-07'; Verified = '2026-12-07'; Undone = '2026-12-07'; UndoHow = 'Stop-Service CertSvc (the HowToUndo, the same action as the inject), then the script again (exit code 0); a second run said nothing to do (exit 0); the service caught while stopping: the script waited, then fixed it; the CA answered the second certutil -ping (F11-1); backup folders under %ProgramData% for Administrators and SYSTEM only'; Commit = '77c70e3f601f60d2d17460eb5f82f68c5fbdf411'; ProvenHash = 'c37326929274a2c26b21166e98ef2b74f29d80873114b2e997705e068f96b1d5'; TextHash = '422456929e66ecf21b56c83b9e5c63b8a1cf4548a21f4d22e3348b7a743d539d' }
            Script         = @'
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
'@
        },
        @{
            Id             = 'RP-05'
            Title          = 'Put the "Certificate Service DCOM Access" entry back into the machine-wide DCOM limits of a CA host'
            ScriptName     = 'Fix-CaDcomLimits.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered: the health check cannot confirm the cause this script repairs, because it does not read the machine-wide DCOM limits of the CA host (an "access denied" from the CA is only a symptom). The script itself was proven in a lab.'
            Repairs        = 'ca-dcom-limits-missing-entry'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'PERMISSION_DENIED'; Topic = 'RPC_ACCESS_DENIED' }
            )
            WhyItHappens   = 'AD CS setup writes that group (S-1-5-32-574) into the machine-wide limits (HKLM\SOFTWARE\Microsoft\Ole, MachineAccessRestriction and MachineLaunchRestriction) once, and records that in the CA''s SetupStatus flag SETUP_DCOM_SECURITY_UPDATED_FLAG. If the limits are later replaced (an in-place upgrade, a policy, a hand edit), the flag stays set and the CA never writes them again.'
            WhyTheFixWorks = 'Clearing the flag makes the CA service write its DCOM security again at the next start; the restart applies it.'
            Safety         = 'The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). The script stops without a change when both limits already carry the group''s entry, when this is not a CA host, or when the group itself does not hold Authenticated Users (then the group is the cause: add the member instead, the Microsoft default). Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the CA host.'
            WhereToRun     = 'On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.'
            HostFrom       = @{ Field = 'Endpoint'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)(?:\\.*)?$' }
            Parameters     = @(
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-05-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of HKLM\SOFTWARE\Microsoft\Ole and of the CA configuration key (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads both machine-wide limits (both carry the group''s entry) and checks that CertSvc runs. Then run the health check as a normal user about a minute later: the "turned down this account''s request to read the CA" finding is gone and the CA is read (in the lab both accounts'' runs equalled the baseline).'
            HowToUndo      = 'Run the line the script printed after "Undo:". It imports the saved Ole and CA configuration keys and restarts Certificate Services.'
            RiskLevel      = 'High: it changes machine-wide COM security of a CA host (through the CA''s own setup step) and restarts the CA; it refuses when this is not a CA host or when the group lacks Authenticated Users (then the group is the cause).'
            RestartImpact  = 'Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after the restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried (here the script waits 10 seconds).'
            ProvenOn       = '2026-12-05'
            Proof          = @{ Session = 'FIX-6'; Injected = '2026-12-05'; Detected = '2026-12-05'; Fixed = '2026-12-05'; Verified = '2026-12-05'; Undone = '2026-12-05'; UndoHow = 'the printed undo line run, the fault back, then the script again; refused: a stopped CA, a host without Certificate Services, a second run'; History = 'Repaired in FIX-6 for AUDIT-6B A6B-11; not offerable while its cause cannot be confirmed (docs/ROADMAP.md, engine gaps: reading the DCOM limits needs an owner decision) (refused while Certificate Services is not running; an undo command is printed; the backup is kept under ProgramData) and re-proven in the lab in FIX-6. Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2, D45): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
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
'@
        },
        @{
            Id             = 'RP-06'
            Title          = 'Turn on CA auditing (audit filter and the "Certification Services" audit subcategory)'
            ScriptName     = 'Fix-CaAuditing.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered yet: the script was revised and proven again in a lab, and it waits for an independent check before it can be offered.'
            Repairs        = 'ca-audit-filter-incomplete'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'NOT_CONFIGURED'; Topic = 'CA_AUDIT_OFF' }
            )
            WhyItHappens   = 'AD CS setup leaves auditing off. Two switches are needed: the CA decides what to audit (AuditFilter, 127 = all seven event groups: start/stop, backup/restore, certificate requests, revocation and CRLs, CA security, key archival, CA configuration), and Windows decides whether the Security log records it (the Object Access subcategory "Certification Services"). Either one off = no events.'
            WhyTheFixWorks = 'Both switches on, then a service restart so the CA reads its filter. The filter becomes 127 (all seven event groups): a filter chosen on purpose to audit only some groups is replaced by all of them; the script says so before the change and its undo puts the old value back.'
            Safety         = 'The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). It sets the audit filter to 127 (every CA event category): a filter chosen to audit only some categories is replaced by all of them. The script changes nothing when both switches are already on. If a Group Policy sets the audit policy (Advanced Audit Policy Configuration), set the subcategory there instead: the script reports when its setting did not stick. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the CA host.'
            WhereToRun     = 'On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.'
            HostFrom       = @{ Field = 'Endpoint'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)(?:\\.*)?$' }
            Parameters     = @(
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-06-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the old AuditFilter value and of the audit policy (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads AuditFilter (127) and the audit subcategory (Success and Failure) and looks for event 4880 in the Security log. Then run the health check as an administrator: the Warning "CA auditing is off" is gone for that CA (a normal user gets "needs rights" either way).'
            HowToUndo      = 'Run the line the script printed after "Undo:". It puts the old audit filter back (or removes it when it was not set), restores the saved audit policy and restarts Certificate Services.'
            RiskLevel      = 'Low: it turns on auditing that Microsoft recommends; the CA restarts for about a second and the Security log receives more events.'
            RestartImpact  = 'Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after the restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried.'
            ProvenOn       = '2026-12-05'
            Proof          = @{ Session = 'FIX-6'; Injected = '2026-12-05'; Detected = '2026-12-05'; Fixed = '2026-12-05'; Verified = '2026-12-05'; Undone = '2026-12-05'; UndoHow = 'the printed undo line run, the fault back, then the script again; refused: a stopped CA, a host without Certificate Services, a second run'; History = 'Repaired in FIX-6 for AUDIT-6B A6B-11 and A6B-12 (refused while Certificate Services is not running; the audit policy is read as a number from an auditpol backup, the same in every display language; the entry says that a chosen subset of categories is replaced by all of them; an undo command is printed; the backup is kept under ProgramData) and re-proven in the lab in FIX-6. Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2, D45): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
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
'@
        },
        @{
            Id             = 'RP-07'
            Title          = 'Clear the ESC6 policy flag (subject alternative names from request attributes)'
            ScriptName     = 'Fix-CaSanAttributeFlag.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-esc6-flag-set'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC6' }
            )
            WhyItHappens   = 'The flag is set by hand, usually after an old guide for adding names to web server certificates. It turns every template into one where the requester chooses the name. (Microsoft''s May 2022 update makes the CA put the requester''s SID into the certificate, which limits but does not remove the risk.)'
            WhyTheFixWorks = 'Clearing the flag makes the CA ignore SAN request attributes; names come only from the template rules again.'
            Safety         = 'The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). The script changes nothing when the flag is clear. Requests that relied on SAN attributes (rare, old web server procedures) must use a template that lets the requester supply the name instead. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the CA host.'
            WhereToRun     = 'On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.'
            HostFrom       = @{ Field = 'Endpoint'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)(?:\\.*)?$' }
            Parameters     = @(
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-07-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the CA''s policy-module registry key (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads EditFlags (the flag is clear, the other flags are unchanged) and checks that CertSvc runs. Then run the health check as an administrator: the Fail "accepts subject alternative names from request attributes" is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:". It puts the saved value back and restarts Certificate Services.'
            RiskLevel      = 'Medium: the CA restarts, and any request that relied on putting names into request attributes (an old web server procedure) stops working, which is the point.'
            RestartImpact  = 'Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after the restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried.'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'on the sub CA host: refused with exit code 1 and nothing changed on a computer without Certificate Services (and, for RP-09, for a default administrator and while the CA was stopped); fixed (exit 0) with the new restart (stop, start, then the CA asked every 2 seconds until it answered); the printed undo line run (exit 0, "The CA answers again."), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); every CA-side value equal to the saved baseline, Certificate Services running; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = 'bf8171ef008e174f6d98de3b77cee83841a27430'; ProvenHash = '8b20a8808c09c1147df4d50a29e2ee870807d8b068592e55dd2bcf21cb5b01d6'; TextHash = 'ef515ed52eef84e791c6300e604de62b3ddbf47a85551542c14868b7ad887ebe' }
            Script         = @'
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
'@
        },
        @{
            Id             = 'RP-08'
            Title          = 'Enforce encrypted certificate requests on the CA (ESC11)'
            ScriptName     = 'Fix-CaRequestEncryption.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-esc11-not-enforced'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC11' }
            )
            WhyItHappens   = 'The flag is cleared by hand for very old clients (Windows XP/2003) that cannot encrypt, or a CA was installed before the default changed and never updated.'
            WhyTheFixWorks = 'With the flag set the CA refuses requests that are not encrypted, which a relayed NTLM session cannot provide.'
            Safety         = 'The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). The script changes nothing when the flag is set. Clients older than Windows Vista cannot enroll afterwards (none should exist). Clients that are not Windows and request certificates over RPC (DCOM), for example some network devices, appliances or third-party management tools, must use packet privacy as well: check them before the change. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the CA host.'
            WhereToRun     = 'On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.'
            HostFrom       = @{ Field = 'Endpoint'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)(?:\\.*)?$' }
            Parameters     = @(
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-08-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the old InterfaceFlags value (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads InterfaceFlags (the flag is set, the others unchanged) and checks that CertSvc runs. Then run the health check as an administrator: the Warning "does not require encrypted certificate requests over RPC" is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:". It puts the saved value back and restarts Certificate Services.'
            RiskLevel      = 'Medium: the CA restarts, and clients older than Windows Vista can no longer enroll over RPC.'
            RestartImpact  = 'Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after the restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried.'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'on the sub CA host: refused with exit code 1 and nothing changed on a computer without Certificate Services (and, for RP-09, for a default administrator and while the CA was stopped); fixed (exit 0) with the new restart (stop, start, then the CA asked every 2 seconds until it answered); the printed undo line run (exit 0, "The CA answers again."), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); every CA-side value equal to the saved baseline, Certificate Services running; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = 'bf8171ef008e174f6d98de3b77cee83841a27430'; ProvenHash = '53bb609b33c56677d70214b3e2ab7f7d640551ea266316a29a503f3870971a37'; TextHash = '8e6ca1852b9cf4c632e500b250cec4480c9687664d467dd031aa1523b6b2ea95' }
            Script         = @'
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
'@
        },
        @{
            Id             = 'RP-09'
            Title          = 'Take the CA management rights from a broad group (ESC7)'
            ScriptName     = 'Fix-CaSecurityEntry.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-manager-broad-group'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC7'; MessageLike = '* hold Manage CA on *' },
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC7'; MessageLike = 'Broad groups hold CA management rights on *' }
            )
            HostFrom       = @{ Field = 'Endpoint'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)(?:\\.*)?$' }
            WhyItHappens   = 'A broad group was given Manage CA or Issue and Manage Certificates by mistake (often while testing, or to "make enrollment work"), usually on the same entry that gives it Request Certificates.'
            WhyTheFixWorks = 'The CA reads its own security when it starts. The script takes only Manage CA and Issue and Manage Certificates from the group''s Allow entries and keeps every other right of those entries (Read and Request Certificates stay), then restarts the CA so the new security applies.'
            Safety         = 'The script refuses the CA''s default administrators (local Administrators, Domain Admins, Enterprise Admins), a change that would leave nobody with "Manage CA", and a CA whose Certificate Services is not running (a restart would start a CA that may be stopped on purpose). It changes nothing when the principal holds neither right. Security tools: it rewrites the CA''s security value in the registry of a CA host and restarts Certificate Services; monitoring of tier-0 servers may report both, which is expected. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the CA host.'
            WhereToRun     = 'On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Name = 'Sid'; Required = $true; Default = ''; Description = 'The SID of the group to take the CA management rights from, from the finding (S-1-5-...); filled only when the finding names exactly one group.'; FillFrom = @{ Field = 'Message'; Pattern = 'management rights on [^:]+: [^;\[]+\[(S-1-[0-9-]+)\] \([^)]*\): review pattern ESC7' } },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-09-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the CA''s security value. Under ProgramData, not TEMP: the undo needs this file, and TEMP is per account and cleaned by tools. Delete it when the undo is no longer needed (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after it has read the CA security again: the group holds neither management right, every other right of its entries is still there, every other entry is unchanged, and CertSvc runs. A second run says "Result: nothing to do". Then run the health check as an administrator: the Fail naming that group ("review pattern ESC7") is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:". It writes the saved security value back and restarts Certificate Services.'
            RiskLevel      = 'Medium: the group loses its CA management rights (that is the point) and the CA restarts; its other rights stay, and the script refuses the default administrator groups, a change that leaves nobody with "Manage CA", and a stopped CA.'
            RestartImpact  = 'Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after the restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried.'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'on the sub CA host: refused with exit code 1 and nothing changed on a computer without Certificate Services (and, for RP-09, for a default administrator and while the CA was stopped); fixed (exit 0) with the new restart (stop, start, then the CA asked every 2 seconds until it answered); the printed undo line run (exit 0, "The CA answers again."), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); every CA-side value equal to the saved baseline, Certificate Services running; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = 'bf8171ef008e174f6d98de3b77cee83841a27430'; ProvenHash = '65539d4a91bb8df3e5fc16f9b8bf7ba8826d4debab747fe3fd1ef8faff6cae3d'; TextHash = '2ef4cbb796b9e30f6fe3522277cf22ed986e3fc515650d9828998784585a482b' }
            Script         = @'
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
'@
        },
        @{
            Id             = 'RP-26'
            Title          = 'Let the CA write the SID security extension again (ESC16)'
            ScriptName     = 'Fix-CaSidExtension.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-esc16-sid-extension-disabled'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC16' }
            )
            WhyItHappens   = 'The OID was added to the list by hand, usually to work around clients or devices that failed on the new extension after the May 2022 update, and never removed. Without the extension, domain controllers in full enforcement mode reject the certificates for sign-in, and in compatibility mode they fall back to weak name mapping, which is what ESC16 abuses.'
            WhyTheFixWorks = 'Removing exactly that OID from DisableExtensionList makes the CA write the SID extension again into certificates it issues from now on; the other entries of the list stay as they are. Certificates issued before keep lacking it until they are renewed.'
            Safety         = 'The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). The script changes nothing when the OID is not in the list, and it removes only that one entry. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the CA host.'
            WhereToRun     = 'On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window.'
            HostFrom       = @{ Field = 'Endpoint'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)(?:\\.*)?$' }
            Parameters     = @(
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-26-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the CA''s policy-module registry key (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes (the OID is gone from DisableExtensionList, the other entries are unchanged and CertSvc runs); a second run says "Result: nothing to do". Then run the health check as an administrator: the finding "leaves the security identifier (SID) extension out of every certificate it issues" is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:". It puts the saved value back and restarts Certificate Services.'
            RiskLevel      = 'Medium: the CA restarts, and a client or device that failed on the SID extension (the reason it was disabled) may fail again with new certificates; test such devices first.'
            RestartImpact  = 'Restarts Certificate Services: about 1 second (the CA answered again 0.5 to 0.7 seconds after a restart in the lab; the script then waits 5 seconds); a certificate request or CRL signing in that second fails and is retried'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'on the sub CA host: refused with exit code 1 and nothing changed on a computer without Certificate Services (and, for RP-09, for a default administrator and while the CA was stopped); fixed (exit 0) with the new restart (stop, start, then the CA asked every 2 seconds until it answered); the printed undo line run (exit 0, "The CA answers again."), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); every CA-side value equal to the saved baseline, Certificate Services running; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = 'bf8171ef008e174f6d98de3b77cee83841a27430'; ProvenHash = 'f71eea6d4b9a9d5fa98c1b72712b46e9d5e553d8a2eb07d6e04aad8133482a59'; TextHash = 'bc0058ac65c3d381996928e76c072deb463c73d9b4fd10da6b83c16496d8eafe' }
            Script         = @'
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
'@
        },
        @{
            Id             = 'RP-43'
            Title          = 'Turn off a Windows Firewall block rule you name on the CA host''s RPC ports'
            ScriptName     = 'Fix-CaFirewallBlock.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered: the health check cannot confirm the cause this script repairs, because it does not read the firewall rules of the CA host (a timeout on TCP 135 is only a symptom). The script itself was proven in a lab and waits for an independent check.'
            Repairs        = 'ca-host-firewall-block'
            Class          = 'Repair'
            AppliesTo      = @(@{ Category = 'CA'; StatusCode = 'TIMEOUT'; Topic = 'NETWORK_TIMEOUT'; MessageLike = '*does not accept RPC connections*' })
            WhyItHappens   = 'A block rule added by hand or by a hardening script (often for a whole subnet) also covers the ports that AD CS setup opened with its own allow rules (group "Certification Authority"); in Windows Firewall a block rule wins over an allow rule. Or the CA''s own allow rules were turned off.'
            WhyTheFixWorks = 'With no block rule covering TCP 135 and the CA''s RPC ports for that address, and the CA''s allow rules on, the endpoint mapper and certsrv.exe accept the connection again.'
            Safety         = 'The script first only lists the local block rules that cover the address on the CA''s RPC ports (and the CA''s own allow rules that are off) and stops. It changes only rules named with -RuleName that are on that list, refuses a block rule that blocks more than the CA ports (any port, or other ports beside them) and every Group Policy rule, disables rules (never deletes them) and exports the whole firewall policy first. Security tools: it turns off a firewall rule on a tier-0 server; monitoring may report it, which is expected. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the CA host.'
            WhereToRun     = 'On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window. When nothing on the CA host blocks the address, the block is in a network firewall between the two computers.'
            Parameters     = @(
                @{ Name = 'FromAddress'; Required = $true; Default = ''; Description = 'The IPv4 address of a computer that cannot reach the CA (for example the computer the health check ran on).' },
                @{ Name = 'RuleName'; Required = $false; Default = ''; Description = 'The name (not the display name) of each rule to change, from the list the first run prints. Without it the script only lists the rules.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-43-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the firewall policy export. Under ProgramData, not TEMP: TEMP is per account and cleaned by tools. Delete it when the undo is no longer needed (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'Without -RuleName the script lists the rules and ends with "Result: nothing changed". With it, it ends with "Result: fixed" only when the named rules are in their new state, no other local rule still blocks that address and the endpoint mapper listens; a second run says "Result: nothing to do". Then, on the computer that failed: certutil -config "<host>\<CA name>" -ping, and run the health check: the CA is read again.'
            HowToUndo      = 'Run the line the script printed after "Undo:". It turns each rule the script changed back to its old state. The whole policy export (netsh advfirewall import) is a last resort: it replaces every rule.'
            RiskLevel      = 'High: a block rule on a CA host is often deliberate (tiering: only a management network may reach the CA), and turning it off opens the CA''s RPC ports to every address the rule covered. The script lists the rules first and changes only a rule you name after checking it with its owner, never one that blocks more than the CA ports.'
            RestartImpact  = 'None: firewall rules apply at once; nothing restarts.'
            ProvenOn       = '2026-12-05'
            Proof          = @{ Session = 'FIX-6'; Injected = '2026-12-05'; Detected = '2026-12-05'; Fixed = '2026-12-05'; Verified = '2026-12-05'; Undone = '2026-12-05'; UndoHow = 'the printed undo line run, the fault back, then the script again; listed and stopped without -RuleName; refused: a wide rule (more than the CA ports), a name not on the list, a host without Certificate Services, a second run'; History = 'Repaired in FIX-6 for AUDIT-6B A6B-09 (the script lists the rules and stops; it changes only a rule named with -RuleName, refuses a rule that blocks more than the CA ports, says High risk and prints an undo) and re-proven in the lab in FIX-6. Not offerable while its cause cannot be confirmed: a timeout on TCP 135 is a symptom, and reading the CA host''s firewall rules needs an owner decision (docs/ROADMAP.md, engine gaps). Waits for that, for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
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
'@
        }
    )
}
