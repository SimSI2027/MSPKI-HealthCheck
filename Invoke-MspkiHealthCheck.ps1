<#
.SYNOPSIS
MSPKI Health Check: read-only, self-discovering health check for Microsoft AD CS.

.DESCRIPTION
Run on any domain-joined Windows computer with Windows PowerShell 5.1. No configuration file, no
installation, no external modules. Output goes to <OutputPath>\<yyyyMMdd-HHmmss>\.

Exit codes: 0 passed, 2 informational, 3 warnings, 4 failures, 5 incomplete (a check could not be completed:
unsupported here, an error, a CA or service that could not be asked), 6 incomplete (permissions). A check that is
not applicable or skipped by design does not make a run incomplete.

.PARAMETER OutputPath
Root folder for run output. Default: the out folder next to this script. Each run writes results.json,
findings.csv, report.html and run.log to a new timestamped sub-folder.

.PARAMETER TimeoutSeconds
Base timeout for each network probe. Default 5.

.PARAMETER SkipNetwork
Read AD only; do not contact CAs or other hosts.

.PARAMETER NoOpen
Do not open report.html in the default browser at the end of the run. By default the report is opened only when the session is
interactive (a person at the console); in a scheduled task or a service the browser is never started, with or without -NoOpen.

.PARAMETER UseSystemProxy
Lets the HTTP probes use the system proxy settings, without credentials. By default the probes connect directly: no proxy and no
automatic proxy detection (WPAD) is involved.

.PARAMETER IncludeNdesAdminProbe
Also sends the one anonymous request to the NDES admin page. Off by default: an admin page that is wrongly open to anonymous users
creates a challenge password on the server when it is requested, so that request is a write to a remote system.

.PARAMETER RootCaWarningDays
Days before a root CA certificate expires when a warning is raised (default 730; critical default 365).

.PARAMETER IssuingCaWarningDays
Days before a subordinate CA certificate expires when a warning is raised (default 180; critical default 90).

.PARAMETER RootCrlWarningPercent
Percentage of a root CA CRL's lifetime after which a warning is raised (default 75; critical default 95).
The IssuingCrl* parameters do the same for CRLs of subordinate CAs.

.PARAMETER CrlPublicationGraceMinutes
When a CDP location serves an older CRL than the CA holds: within this many minutes of the CA creating its newer
CRL the finding is STALE_DATA (publication may be in progress); after that it is PUBLICATION_FAIL (default 60).

.PARAMETER IncludeIssuedCertificates
Also reads, read-only, the certificates each Enterprise CA issued (request id, template, requester, common name, validity,
serial number, status, key algorithm and length; never a certificate or a key) and writes issued-certificates.csv with summaries in
results.json; Quantum Readiness counts the certificates per algorithm. Off by default:
a CA database can be very large. Needs the CA administration view component (AD CS management tools) on this computer and Read
permission on the CA; otherwise each CA gets a status that says which one is missing.

.PARAMETER IssuedCertificateMaxRows
The most rows read per CA with -IncludeIssuedCertificates (default 50000). The result says when a CA held more.

.PARAMETER DecommissionCA
"Decommission readiness" (report section and decommission-readiness.csv) for these CA names only (default: every CA of the run). It
 lists what still depends on a CA before it is retired; read-only, from the data the run collects anyway.

.PARAMETER WatchAddress
Addresses whose certificate the run reads and reports (the watch-list): a host name, host:port, an IP address or an https:// URL. For
each one the run makes one TLS handshake (nothing else is sent: no web request, no sign-in) and reports the subject, the alternative
names, the issuer chain, the expiry (30 days for the server certificate; the CA thresholds above for the CAs in the chain), whether the
chain is trusted on this computer and whether the name used matches. Empty by default; nothing is contacted with -SkipNetwork.

.PARAMETER MigrationPlan
Migration Planner: a plan for replacing this PKI server (host name, or the name of a CA on it; an offline root by its CA name). Written as
migration-plan.json, .md and .html in the run folder. Read-only: the runbook commands are text for a person; the tool never runs them, and
the plan never changes the exit code. -MigrationTarget and -MigrationTargetOS name the planned new server (never verified).

.PARAMETER MigrationBefore
A results.json saved before the move: the plan's CA is compared with it (migration-compare.json and .md).

.PARAMETER MigrationOfflineRootEvidence
A results.json made by running this tool on the offline root itself: extra evidence for that root only, labelled
with its source computer and date, read-only (never a finding, never a fix script), shown as stale when older than 30 days.
A file forged with care, consistently in every place, cannot be told from a genuine one: the import only checks that the file is
complete, was written by this product and fits this run. So what the plan takes from it is only as trustworthy as the file: use a
file you made on the root yourself, or one from a person you trust, kept where no one else could change it.

.EXAMPLE
.\Invoke-MspkiHealthCheck.ps1

.EXAMPLE
.\Invoke-MspkiHealthCheck.ps1 -MigrationPlan ca01.corp.example.test -MigrationTarget ca03.corp.example.test

.EXAMPLE
.\Invoke-MspkiHealthCheck.ps1 -WatchAddress router01.corp.example.test, https://192.0.2.1

.EXAMPLE
.\Invoke-MspkiHealthCheck.ps1 -OutputPath D:\Reports -TimeoutSeconds 10
#>
[CmdletBinding()]
param(
    [string]$OutputPath,
    [ValidateRange(1, 120)][int]$TimeoutSeconds = 5,
    [switch]$SkipNetwork,
    [switch]$NoOpen,
    [switch]$UseSystemProxy,
    [switch]$IncludeNdesAdminProbe,
    [ValidateRange(1, 36500)][int]$RootCaWarningDays = 730,
    [ValidateRange(1, 36500)][int]$RootCaCriticalDays = 365,
    [ValidateRange(1, 36500)][int]$IssuingCaWarningDays = 180,
    [ValidateRange(1, 36500)][int]$IssuingCaCriticalDays = 90,
    [ValidateRange(1, 100)][int]$RootCrlWarningPercent = 75,
    [ValidateRange(1, 100)][int]$RootCrlCriticalPercent = 95,
    [ValidateRange(1, 100)][int]$IssuingCrlWarningPercent = 75,
    [ValidateRange(1, 100)][int]$IssuingCrlCriticalPercent = 95,
    [ValidateRange(1, 1440)][int]$CrlPublicationGraceMinutes = 60,
    [switch]$IncludeIssuedCertificates,
    [ValidateRange(1, 1000000)][int]$IssuedCertificateMaxRows = 50000,
    [string[]]$DecommissionCA = @(),
    [string[]]$WatchAddress = @(),
    [string]$MigrationPlan = '',
    [string]$MigrationTarget = '',
    [string]$MigrationTargetOS = '',
    [string]$MigrationBefore = '',
    [string]$MigrationOfflineRootEvidence = ''
)

# Constrained Language Mode (AppLocker or WDAC) blocks COM objects, System.DirectoryServices, sockets and WPF. Say so now and stop,
# before anything is loaded or written, instead of failing part-way with generic errors (audit 2 M13).
if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') {
    Write-Host ('MSPKI Health Check cannot run in this PowerShell session: it is in {0} mode instead of FullLanguage. The usual cause is Constrained Language Mode, which Windows applies to unsigned scripts when AppLocker or Windows Defender Application Control (WDAC) restricts them. ' -f $ExecutionContext.SessionState.LanguageMode)
    Write-Host 'The tool needs Full Language mode because it uses COM objects, System.DirectoryServices, network sockets and, for the window, WPF, which Constrained Language Mode blocks. Ask the administrator who manages the application control policy to allow or sign these scripts, or run them on a computer where they are allowed. Nothing was changed on this computer.'
    exit 5
}
# The default is set here, not in the parameter block: $PSScriptRoot is not reliable in parameter defaults of an advanced script.
if (-not $OutputPath) { $OutputPath = Join-Path $PSScriptRoot 'out' }
$module = Join-Path $PSScriptRoot 'src\MspkiHealthCheck.psd1'
try { Import-Module $module -Force -ErrorAction Stop }
catch {
    Write-Host ('MSPKI Health Check could not load its module: {0}' -f $_.Exception.Message)
    exit 5
}

$run = @{
    OutputPath = $OutputPath; TimeoutSeconds = $TimeoutSeconds; SkipNetwork = $SkipNetwork
    UseSystemProxy = $UseSystemProxy; IncludeNdesAdminProbe = $IncludeNdesAdminProbe
    RootCaWarningDays = $RootCaWarningDays; RootCaCriticalDays = $RootCaCriticalDays
    IssuingCaWarningDays = $IssuingCaWarningDays; IssuingCaCriticalDays = $IssuingCaCriticalDays
    RootCrlWarningPercent = $RootCrlWarningPercent; RootCrlCriticalPercent = $RootCrlCriticalPercent
    IssuingCrlWarningPercent = $IssuingCrlWarningPercent; IssuingCrlCriticalPercent = $IssuingCrlCriticalPercent
        CrlPublicationGraceMinutes = $CrlPublicationGraceMinutes
    IncludeIssuedCertificates = $IncludeIssuedCertificates; IssuedCertificateMaxRows = $IssuedCertificateMaxRows
    DecommissionCA = $DecommissionCA
    WatchAddress = $WatchAddress
    MigrationPlan = $MigrationPlan; MigrationTarget = $MigrationTarget; MigrationTargetOS = $MigrationTargetOS; MigrationBefore = $MigrationBefore
    MigrationOfflineRootEvidence = $MigrationOfflineRootEvidence
}
try { $result = Start-MspkiHealthCheck @run }
catch {
    Write-Host ('MSPKI Health Check stopped with an error: {0}' -f $_.Exception.Message)
    exit 5
}

$counts = $result.Findings | Group-Object Status | Sort-Object Name | ForEach-Object { '{0}={1}' -f $_.Name, $_.Count }
Write-Host ('MSPKI Health Check finished: {0} finding(s) [{1}]' -f @($result.Findings).Count, ($counts -join ', '))
foreach ($f in @($result.Findings | Where-Object { $_.Status -notin @('Pass', 'Information') -or $_.StatusCode -ne 'OK' })) {
    Write-Host ('  {0,-11} {1,-18} {2}' -f $f.Status, $f.StatusCode, $f.Message)
}
Write-Host ('Results: {0}' -f $(if ($result.ResultsPath) { $result.ResultsPath } else { 'the file results.json could not be written (see above); nothing of this run is saved in it' }))
if ($result.CsvPath) { Write-Host ('CSV:     {0}' -f $result.CsvPath) }
if ($null -ne $result.Inventory -and $null -ne $result.Inventory.PSObject.Properties['MigrationPlan']) {
    $mp = $result.Inventory.MigrationPlan
    if ($null -ne $mp.PSObject.Properties['Error']) { Write-Host ('Migration plan not built: {0}' -f $mp.Error) }
    else {
        Write-Host ('Migration: {0}' -f (Join-Path $result.OutputFolder 'migration-plan.html'))
        if ($null -ne $mp.PSObject.Properties['BeforeFile'] -and $null -ne $mp.BeforeFile -and [string]$mp.BeforeFile.State -ne 'Read') { Write-Host ('  {0}' -f $mp.BeforeFile.Reason) }
        if ($null -ne $mp.OfflineRootEvidence -and [string]$mp.OfflineRootEvidence.State -ne 'Accepted') { Write-Host ('  {0}' -f $mp.OfflineRootEvidence.Reason) }
        elseif ($null -ne $mp.OfflineRootEvidence -and [string]$mp.OfflineRootEvidence.UsedFor) { Write-Host ('  Offline-root evidence: {0}. {1}' -f $mp.OfflineRootEvidence.Label, $mp.OfflineRootEvidence.Limit) }
        elseif ($null -ne $mp.OfflineRootEvidence) { Write-Host ('  Offline-root evidence: {0}' -f $mp.OfflineRootEvidence.Note) }
    }
}
if ($result.ReportPath) { Write-Host ('Report:  {0}' -f $result.ReportPath) }
Write-Host ('Exit code: {0}' -f $result.ExitCode)
# Open the report (opt out with -NoOpen). Invoke-Item hands the one file this run just wrote to the shell; nothing else is started.
if ($result.ReportPath -and -not $NoOpen -and [Environment]::UserInteractive) {
    try { Invoke-Item -LiteralPath $result.ReportPath -ErrorAction Stop }
    catch { Write-Host ('The report could not be opened: {0}' -f $_.Exception.Message) }
}
exit $result.ExitCode
