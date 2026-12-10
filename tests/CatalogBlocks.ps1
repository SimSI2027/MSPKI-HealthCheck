# NIGHT-3 (owner decisions F11-2 and D45): the shared parts of the "Copy fix script" catalog. Every catalog script is copied and run on its
# own, so it cannot load a shared file: each script carries these parts word for word, and tests/Night3.CatalogConvention.Tests.ps1 checks
# that it does. Dot-sourced by the tests only; the product never reads this file.
#
# Result block (every script revised in NIGHT-3): every outcome prints one "Result:" line, then the printed undo line once the script has
# one, and ends the script with its exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the
# state before the change is in the backup folder the script printed). An unexpected error is caught by the trap and reported the same way,
# never as a PowerShell error block. "Changed" ($changed) is set just before the first change; $undo just before it too.
$script:CatalogResultBlock = @'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
'@

# CA restart block (every script that restarts Certificate Services, D45): before the change the service is given up to 60 seconds to
# settle (Wait-SvcState); the restart stops and starts it with a time limit on each step, then asks the CA (certutil -ping) every 2 seconds
# for up to 60 seconds, because the CA answers a second or two after the service reports Running (F11-1). Restart-CaService returns '' when
# the CA answers again, otherwise one plain sentence saying what went wrong.
$script:CatalogCaRestartBlock = @'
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
'@

# The precheck every CA-restart script makes before anything else changes: the service has settled, and it runs (a stopped CA is refused,
# because the restart would start a CA that may be stopped on purpose).
$script:CatalogCaRunningCheck = @'
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): this script restarts it, which would start a CA that may be stopped on purpose. Start the CA first if it should run, then run the script again. Nothing was changed.' -f $svcState) }
'@

# The header line every revised script carries (next to "Undo:").
$script:CatalogExitHeader = 'Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway'
