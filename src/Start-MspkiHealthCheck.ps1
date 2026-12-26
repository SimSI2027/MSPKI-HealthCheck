function Start-MspkiHealthCheck {
    <#
    .SYNOPSIS
    Runs the MSPKI Health Check and writes results.json, findings.csv, report.html and run.log to <OutputPath>\<yyyyMMdd-HHmmss>\.

    .DESCRIPTION
    Read-only. Discovers the forest, domain controller, PKI containers, Enterprise CAs, every CA
    certificate generation and the CA properties (or records why they could not be read).
    Returns an object with OutputFolder, ResultsPath, CsvPath, ReportPath, ExitCode, Findings, Inventory and RunInfo.

    .PARAMETER OutputPath
    Root folder for run output. A new timestamped sub-folder is created for each run.

    .PARAMETER TimeoutSeconds
    Base timeout for each network probe (DNS, TCP). LDAP and CA calls use a multiple of it.

    .PARAMETER SkipNetwork
    Reads AD only; does not contact CAs or other hosts.

    .PARAMETER UseSystemProxy
    Lets the HTTP probes use the system proxy settings (without credentials). By default they connect directly, so that no
    proxy and no automatic proxy detection is involved.

    .PARAMETER IncludeNdesAdminProbe
    Also sends the one anonymous request to the NDES admin page. Off by default: an admin page that is wrongly open to
    anonymous users creates a challenge password on the server when it is requested.

    .PARAMETER WatchAddress
    Addresses (host, host:port, IP address or https:// URL) whose certificate the run reads with one TLS handshake each and reports:
    subject, alternative names, issuer chain, expiry, chain trust from this computer and the name match (LAB-5 watch-list).
    A full http:// or https:// SCEP service address in the list may also confirm a probable NDES host, only when this run resolves it,
    gets valid NDES answers there and matches it with the probable host by DNS name and AD computer object (FIX-9, L5-G3).

    .PARAMETER MigrationPlan
    Migration Planner (NIGHT-2 MIG-1, DAY-3 MIG-2): a plan for replacing this PKI server (its host name, or the name of a CA on it; an
    offline root by its CA name): the CA and the other roles on it (Web Enrolment, OCSP, CEP, CES, NDES, web publishing). As an
    administrator it also reads, on that server only, the Online Responder's configurations, IIS_IUSRS, IIS and the permissions of the
    publishing shares (read-only, D66). Facts, rules, verdict, runbook and the Migration view, written as migration-plan.json, .md and .html.
    Never a finding, never the exit code. -MigrationTarget and -MigrationTargetOS are planned values, never verified.

    .PARAMETER MigrationBefore
    A results.json saved before the move: the plan's CA is compared with it (migration-compare.json and .md).

    .PARAMETER MigrationOfflineRootEvidence
    MIG-3 (D82): a results.json made by running this tool on the offline root itself; extra evidence for that root only, labelled with its
    source computer and date, read-only, stale past 30 days (Import-MspkiOfflineRootEvidence). A file forged with care, consistently in every
    place, cannot be told from a genuine one: the import only checks that the file is complete, was written by this product and fits this
    run. So what the plan takes from it is only as trustworthy as the file: use a file you made on the root yourself, or one from a person
    you trust, kept where no one else could change it.

    .PARAMETER Control
    Optional object from New-MspkiRunControl, for a caller that runs this function in another runspace (the GUI). Setting
    $Control.Cancel to $true stops the run at the next stage or probe (partial results are still written); progress messages
    are added to $Control.Queue. Without it nothing changes.

    .EXAMPLE
    Start-MspkiHealthCheck -OutputPath .\out
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$OutputPath,
        [ValidateRange(1, 120)][int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork,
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
        # BUILD-3 F3: limit "Decommission readiness" to these CA names (default: every CA of the run).
        [string[]]$DecommissionCA = @(),
        # LAB-5: addresses whose certificate the run reads and reports (watch-list); empty by default.
        [string[]]$WatchAddress = @(),
        # NIGHT-2 (MIG-1): a migration plan ("Replace a server", CA role) for this PKI server (host name or CA name); empty = none.
        [string]$MigrationPlan = '',
        [string]$MigrationTarget = '',
        [string]$MigrationTargetOS = '',
        # A results.json saved before the move: the plan's CA is compared with it (before and after).
        [string]$MigrationBefore = '',
        # MIG-3 (D82): a results file made on the offline root itself, evidence for that root only.
        [string]$MigrationOfflineRootEvidence = '',
        [hashtable]$Control = $null
    )
    # The tool needs Full Language mode (audit 2 M13); stop before anything is written.
    $languageMode = Get-MspkiLanguageModeStatus
    if (-not $languageMode.IsFull) { throw $languageMode.Message }
    # The user's language settings must not change the result (Culture.ps1). Restored at the end of the run.
    $userCulture = Set-MspkiFixedCulture
    Set-MspkiRunControl -Control $Control
    $thresholds = Get-MspkiThreshold -Override @{
        RootCaWarningDays = $RootCaWarningDays; RootCaCriticalDays = $RootCaCriticalDays
        IssuingCaWarningDays = $IssuingCaWarningDays; IssuingCaCriticalDays = $IssuingCaCriticalDays
        RootCrlWarningPercent = $RootCrlWarningPercent; RootCrlCriticalPercent = $RootCrlCriticalPercent
        IssuingCrlWarningPercent = $IssuingCrlWarningPercent; IssuingCrlCriticalPercent = $IssuingCrlCriticalPercent
        CrlPublicationGraceMinutes = $CrlPublicationGraceMinutes
    }
    Set-MspkiWebProbeOption -UseSystemProxy:$UseSystemProxy
    $runInfo = Initialize-MspkiRun -Parameters @{
        OutputPath = $OutputPath; TimeoutSeconds = $TimeoutSeconds; SkipNetwork = [bool]$SkipNetwork
        UseSystemProxy = [bool]$UseSystemProxy; IncludeNdesAdminProbe = [bool]$IncludeNdesAdminProbe
        RootCaWarningDays = $RootCaWarningDays; RootCaCriticalDays = $RootCaCriticalDays
        IssuingCaWarningDays = $IssuingCaWarningDays; IssuingCaCriticalDays = $IssuingCaCriticalDays
        RootCrlWarningPercent = $RootCrlWarningPercent; RootCrlCriticalPercent = $RootCrlCriticalPercent
        IssuingCrlWarningPercent = $IssuingCrlWarningPercent; IssuingCrlCriticalPercent = $IssuingCrlCriticalPercent
        CrlPublicationGraceMinutes = $CrlPublicationGraceMinutes
        IncludeIssuedCertificates = [bool]$IncludeIssuedCertificates; IssuedCertificateMaxRows = $IssuedCertificateMaxRows
        DecommissionCA = (@($DecommissionCA) -join ', ')
        WatchAddress = (@($WatchAddress | Where-Object { $_ } | ForEach-Object { (ConvertTo-MspkiWatchTarget -Address $_).Address }) -join ', ')
        MigrationPlan = $MigrationPlan; MigrationTarget = $MigrationTarget; MigrationTargetOS = $MigrationTargetOS; MigrationBefore = $(if ($MigrationBefore) { Split-Path -Leaf $MigrationBefore } else { '' })
        MigrationOfflineRootEvidence = $(if ($MigrationOfflineRootEvidence) { Split-Path -Leaf $MigrationOfflineRootEvidence } else { '' })
    }
    $folder = New-MspkiOutputFolder -Root $OutputPath
    Start-MspkiLogFile -Path (Join-Path $folder 'run.log')
    Write-MspkiLog -Message ('{0} {1} started. Run id {2}.' -f $script:MspkiToolName, $runInfo.ToolVersion, $runInfo.RunId)
    Write-MspkiLog -Message ('PowerShell {0} ({1}), CLR {2}, .NET Framework {3} (release {4}), OS {5}, admin: {6}' -f $runInfo.PSVersion, $runInfo.PSEdition, $runInfo.ClrVersion, $runInfo.DotNetVersion, $runInfo.DotNetRelease, $runInfo.OSVersion, $runInfo.IsAdmin)
    Write-MspkiLog -Message ('Options: timeout {0} s, SkipNetwork {1}, HTTP proxy: {2}, NDES admin request: {3}; signature APIs available: {4}; TLS setting of this process: {5}' -f `
        $TimeoutSeconds, [bool]$SkipNetwork, $runInfo.HttpProxy, $(if ($IncludeNdesAdminProbe) { 'sent (opt-in)' } else { 'not sent (default)' }), $runInfo.SignatureApisAvailable, $runInfo.TlsSecurityProtocol)
    $tlsState = Enable-MspkiClientTlsProtocol
    if ($tlsState.Changed) { Write-MspkiLog -Message ('TLS setting of this process raised for the run: {0} -> {1} (restored at the end)' -f $tlsState.Previous, $tlsState.Current) }

    $findings = New-Object System.Collections.ArrayList
    $inventory = $null
    $completed = $false
    $resultsPath = Join-Path $folder 'results.json'
    $exitCode = 5
    $csvPath = ''
    $reportPath = ''
    try {
        if (-not $runInfo.SignatureApisAvailable) {
            [void]$findings.Add((New-MspkiFinding -Category 'Run' -Role 'Run' -Target '.NET Framework' -Status 'Warning' `
                -StatusCode 'UNSUPPORTED' -Confidence 'Confirmed' -Sources 'Local:DotNetFramework' -Stage 'Run' -Scope 'Local' `
                -Message ('Signatures of certificates and CRLs cannot be checked on this computer: .NET Framework {0} (release {1}) lacks the public-key signature APIs (4.6.2 or later is needed).' -f $runInfo.DotNetVersion, $runInfo.DotNetRelease) `
                -Notes 'Every signature check is reported as "could not be checked", never as an invalid signature.'))
        }
        if ($PSVersionTable.PSEdition -ne 'Desktop') {
            [void]$findings.Add((New-MspkiFinding -Category 'Run' -Role 'Run' -Target 'PowerShell' -Status 'Warning' `
                -StatusCode 'UNSUPPORTED' -Confidence 'Confirmed' -Sources 'Local:PSVersionTable' -Stage 'Run' -Scope 'Local' `
                -Message ('This tool targets Windows PowerShell 5.1; running on {0} {1} is not supported.' -f $PSVersionTable.PSEdition, $runInfo.PSVersion)))
        }
        $sw = Start-MspkiStageTimer -Stage 'Discovery'
        $d = $null
        try {
            $d = Invoke-MspkiDiscovery -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork
            foreach ($f in $d.Findings) { [void]$findings.Add($f) }
            $inventory = $d.Inventory
        }
        catch {
            Write-MspkiLog -Level Error -Message ('Discovery stopped: {0}' -f $_.Exception.Message)
            [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                -Target 'Discovery' -Sources 'Run' -Action 'running discovery' -Stage 'Run'))
        }
        Add-MspkiStageTiming -Stage 'Discovery' -Stopwatch $sw

        if ($null -ne $d) {
            # The CA certificate entities must exist before the probes record where each one was seen.
            try { Add-MspkiInventoryToEntityGraph -Inventory $d.Inventory }
            catch { Write-MspkiLog -Level Warning -Message ('Entity graph (discovery part) stopped: {0}' -f $_.Exception.Message) }
            $sw = Start-MspkiStageTimer -Stage 'Analysis:CACertificates'
            try {
                $ctx = $d.Inventory.AdContext
                $dcs = @()
                if ($null -ne $ctx.PSObject.Properties['DomainControllers']) { $dcs = @($ctx.DomainControllers) }
                Reset-MspkiLeadRegistry -LocalDomains @($ctx.ForestDomains) -TrustedDomains @($ctx.TrustedDomains) -DomainControllers $dcs
                Register-MspkiDiscoveredLead -Discovery $d
                $entries = @(Get-MspkiDiscoveredCertificateEntry -Discovery $d)
                foreach ($f in (Test-MspkiCACertificateHealth -Entries $entries -Thresholds $thresholds)) { [void]$findings.Add($f) }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Analysis stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                    -Target 'Analysis' -Sources 'Run' -Action 'analysing CA certificates' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:CACertificates' -Stopwatch $sw
            $sw = Start-MspkiStageTimer -Stage 'Analysis:ADContainers'
            try {
                foreach ($f in (Test-MspkiAdContainerConsistency -Inventory $d.Inventory)) { [void]$findings.Add($f) }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('AD container review stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                    -Target 'ADContainers' -Sources 'Run' -Action 'reviewing the AD PKI containers' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:ADContainers' -Stopwatch $sw
            $sw = Start-MspkiStageTimer -Stage 'Analysis:ADContainerObjects'
            try {
                foreach ($f in (Test-MspkiAdContainerObject -Inventory $d.Inventory)) { [void]$findings.Add($f) }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Template/KRA/OID container review stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                    -Target 'ADContainerObjects' -Sources 'Run' -Action 'reviewing the template, KRA and OID containers' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:ADContainerObjects' -Stopwatch $sw
            # BUILD-4 E4 (B4-12): each Enterprise CA in the Cert Publishers group of every domain of the forest.
            $sw = Start-MspkiStageTimer -Stage 'Analysis:CertPublishers'
            try {
                foreach ($f in @(Invoke-MspkiCertPublishersReview -Inventory $d.Inventory -SkipNetwork:$SkipNetwork -TimeoutSeconds $TimeoutSeconds)) { [void]$findings.Add($f) }
            }
            catch [System.OperationCanceledException] { throw }
            catch {
                Write-MspkiLog -Level Error -Message ('Cert Publishers review stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                    -Target 'CertPublishers' -Sources 'Run' -Action 'reviewing the Cert Publishers groups' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:CertPublishers' -Stopwatch $sw
            $sw = Start-MspkiStageTimer -Stage 'Analysis:Templates'
            try {
                foreach ($f in (Test-MspkiTemplateEnrollmentRisk -Inventory $d.Inventory)) { [void]$findings.Add($f) }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Template review stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                    -Target 'Templates' -Sources 'Run' -Action 'reviewing certificate templates' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:Templates' -Stopwatch $sw
            # FIX-2 B1 (owner decision D11): CA-side settings, read-only on the CA hosts named by AD; "needs rights" without the rights.
            $sw = Start-MspkiStageTimer -Stage 'Discovery:CASettings'
            try {
                $caCfg = Invoke-MspkiCaConfigurationAnalysis -Discovery $d -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork -IsAdministrator $runInfo.IsAdmin
                foreach ($f in $caCfg.Findings) { [void]$findings.Add($f) }
                $inventory | Add-Member -NotePropertyName 'CaSettings' -NotePropertyValue @($caCfg.Summary) -Force
            }
            catch [System.OperationCanceledException] { throw }
            catch {
                Write-MspkiLog -Level Error -Message ('CA-side settings read stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'CA' -Role 'Run' `
                    -Target 'CA-side settings' -Sources 'CAHost:WMI:StdRegProv' -Action 'reading the CA-side settings on the CA hosts' -Scope 'Local'))
            }
            Add-MspkiStageTiming -Stage 'Discovery:CASettings' -Stopwatch $sw
            $sw = Start-MspkiStageTimer -Stage 'Probe:Endpoints'
            try {
                foreach ($f in (Invoke-MspkiEndpointAnalysis -Discovery $d -Thresholds $thresholds -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork)) {
                    [void]$findings.Add($f)
                }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Endpoint checks stopped: {0} | {1}' -f $_.Exception.Message, (($_.ScriptStackTrace -split "`r?`n" | Select-Object -First 6) -join ' <- '))
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                    -Target 'Endpoints' -Sources 'Run' -Action 'checking AIA/CDP/OCSP endpoints' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Probe:Endpoints' -Stopwatch $sw
            Send-MspkiLeadEntityEvent
            $sw = Start-MspkiStageTimer -Stage 'Discovery:LocalPolicy'
            try {
                $cep = Get-MspkiLocalCepPolicy
                foreach ($f in $cep.Findings) { [void]$findings.Add($f) }
                $inventory | Add-Member -NotePropertyName 'CepPolicies' -NotePropertyValue @($cep.Data) -Force
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Local policy read stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'CEP' -Role 'Computer' `
                    -Target 'Enrollment policy servers' -Sources 'Policy:CEP:HKLM' -Action 'reading the enrollment policy servers' -Scope 'Local'))
            }
            Add-MspkiStageTiming -Stage 'Discovery:LocalPolicy' -Stopwatch $sw
            $sw = Start-MspkiStageTimer -Stage 'Probe:EnrollmentServices'
            try {
                foreach ($f in (Invoke-MspkiEnrollmentServiceAnalysis -Discovery $d -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork)) { [void]$findings.Add($f) }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('CEP/CES checks stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                    -Target 'EnrollmentServices' -Sources 'Run' -Action 'checking CEP and CES endpoints' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Probe:EnrollmentServices' -Stopwatch $sw
            Send-MspkiLeadEntityEvent
            $sw = Start-MspkiStageTimer -Stage 'Probe:NDES'
            $ndesHosts = @()
            try {
                # FIX-9 (L5-G3): a SCEP service address in the user's list may confirm a probable NDES host (three steps; never adds a host).
                $ndes = Invoke-MspkiNdesAnalysis -Discovery $d -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork -IncludeAdminProbe:$IncludeNdesAdminProbe -ListedAddress @($WatchAddress)
                foreach ($f in $ndes.Findings) { [void]$findings.Add($f) }
                $ndesHosts = @($ndes.Hosts)
            }
            catch {
                Write-MspkiLog -Level Error -Message ('NDES checks stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'NDES' -Role 'NDESEndpoint' `
                    -Target 'NDES' -Sources 'Run' -Action 'checking NDES / SCEP' -Stage 'Run'))
            }
            $inventory | Add-Member -NotePropertyName 'NdesHosts' -NotePropertyValue $ndesHosts -Force
            # CHECK-5 C5-20: every address of the web names used above, on the port already used.
            try { foreach ($f in @(Get-MspkiDeadAddressFinding -Findings @($findings) -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork)) { [void]$findings.Add($f) } }
            catch [System.OperationCanceledException] { throw }
            catch { Write-MspkiLog -Level Warning -Message ('The single addresses of the web names were not tried: {0}' -f $_.Exception.Message) }
            Add-MspkiStageTiming -Stage 'Probe:NDES' -Stopwatch $sw
            if ($IncludeIssuedCertificates) {
                # Opt-in issued-certificate inventory (REQUIREMENTS IC-01 to IC-05): read-only, paged, capped, cancellable.
                $sw = Start-MspkiStageTimer -Stage 'Discovery:IssuedCertificates'
                try {
                    $issued = Invoke-MspkiIssuedCertificateAnalysis -Discovery $d -MaxRows $IssuedCertificateMaxRows -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork
                    foreach ($f in $issued.Findings) { [void]$findings.Add($f) }
                    $inventory | Add-Member -NotePropertyName 'IssuedCertificates' -NotePropertyValue $issued.Summary -Force
                    if (@($issued.Rows).Count -gt 0) {
                        $icsv = Join-Path $folder 'issued-certificates.csv'
                        Write-MspkiOutputFile -Path $icsv -Content (Add-MspkiCsvToolVersion -Csv (ConvertTo-MspkiIssuedCertificateCsv -Rows @($issued.Rows)) -ToolVersion $runInfo.ToolVersion) -Bom
                        Write-MspkiLog -Message ('Wrote {0} ({1} row(s)).' -f $icsv, @($issued.Rows).Count)
                    }
                }
                catch [System.OperationCanceledException] { throw }
                catch {
                    Write-MspkiLog -Level Error -Message ('Issued-certificate inventory stopped: {0}' -f $_.Exception.Message)
                    [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'CA' -Role 'Run' `
                        -Target 'Issued certificates' -Sources 'CA:CertificateAuthority.View' -Action 'reading the issued certificates of the CAs' -Scope 'Local'))
                }
                Add-MspkiStageTiming -Stage 'Discovery:IssuedCertificates' -Stopwatch $sw
            }
            $sw = Start-MspkiStageTimer -Stage 'Discovery:IntuneConnector'
            try {
                $intune = Invoke-MspkiIntuneConnectorAnalysis -NdesHosts $ndesHosts
                foreach ($f in $intune.Findings) { [void]$findings.Add($f) }
                $inventory | Add-Member -NotePropertyName 'IntuneConnector' -NotePropertyValue $intune.Data -Force
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Intune connector check stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'IntuneConnector' -Role 'IntuneConnector' `
                    -Target 'Intune Certificate Connector' -Sources 'Local:Win32_Service' -Action 'checking this computer for the Intune Certificate Connector' -Scope 'Local'))
            }
            Add-MspkiStageTiming -Stage 'Discovery:IntuneConnector' -Stopwatch $sw
            $sw = Start-MspkiStageTimer -Stage 'Analysis:StaleReferences'
            try {
                foreach ($f in (Invoke-MspkiStaleReferenceAnalysis -Discovery $d -Findings @($findings) -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork)) { [void]$findings.Add($f) }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Stale-reference review stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                    -Target 'StaleReferences' -Sources 'Run' -Action 'reviewing historical and stale references' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:StaleReferences' -Stopwatch $sw
            $sw = Start-MspkiStageTimer -Stage 'Analysis:Hierarchy'
            try {
                foreach ($f in (Invoke-MspkiHierarchyAnalysis -Discovery $d -Findings @($findings) -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork)) { [void]$findings.Add($f) }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Hierarchy review stopped: {0} | {1}' -f $_.Exception.Message, (($_.ScriptStackTrace -split "`r?`n" | Select-Object -First 6) -join ' <- '))
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                    -Target 'Hierarchy' -Sources 'Run' -Action 'reviewing the CA hierarchy (generations, AIA/CDP design, OCSP, TLS, certificate names)' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:Hierarchy' -Stopwatch $sw
            $sw = Start-MspkiStageTimer -Stage 'Analysis:LocalEvidence'
            try {
                foreach ($f in (Invoke-MspkiLocalEvidenceAnalysis -Inventory $inventory)) { [void]$findings.Add($f) }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Local evidence review stopped: {0} | {1}' -f $_.Exception.Message, (($_.ScriptStackTrace -split "`r?`n" | Select-Object -First 6) -join ' <- '))
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'LocalEvidence' -Role 'Computer' `
                    -Target 'LocalEvidence' -Sources 'Run' -Action 'reading this computer''s certificates, enrollment events and policy' -Stage 'Run' -Scope 'Local'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:LocalEvidence' -Stopwatch $sw
            # PQC-2 (owner decision D81): weak-today cryptography in CA certificates and published templates, a health check (it counts).
            # D83: after this computer's certificates were read (evidence of the hash a CA signs with), before the watch-list.
            $sw = Start-MspkiStageTimer -Stage 'Analysis:WeakCryptography'
            try {
                $liveCa = @{}; if ($null -ne $d.PSObject.Properties['CAProperties'] -and $d.CAProperties -is [hashtable]) { $liveCa = $d.CAProperties }
                foreach ($f in @(Test-MspkiWeakCryptography -Inventory $d.Inventory -Findings @($findings) -SkipNetwork:$SkipNetwork -Certificates $d.Certificates -CAProperties $liveCa)) { [void]$findings.Add($f) }
            }
            catch [System.OperationCanceledException] { throw }
            catch {
                Write-MspkiLog -Level Error -Message ('Weak-today cryptography review stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' `
                    -Target 'WeakCryptography' -Sources 'Run' -Action 'reviewing weak-today cryptography' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:WeakCryptography' -Stopwatch $sw
            $sw = Start-MspkiStageTimer -Stage 'Analysis:Identity'
            try {
                foreach ($f in (Invoke-MspkiEndpointIdentityAnalysis -Inventory $inventory -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork)) { [void]$findings.Add($f) }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Endpoint identity review stopped: {0} | {1}' -f $_.Exception.Message, (($_.ScriptStackTrace -split "`r?`n" | Select-Object -First 6) -join ' <- '))
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Identity' -Role 'Computer' `
                    -Target 'Identity' -Sources 'Run' -Action 'recording endpoint identity (DNS, reverse DNS, aliases, TLS names, Server header) and Web Enrollment' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:Identity' -Stopwatch $sw
            # BUILD-4 E4 (B4-01, B4-13): each answering NDES is tied to the CA it issues from (graph link from GetCACert).
            $sw = Start-MspkiStageTimer -Stage 'Analysis:NdesCa'
            try {
                foreach ($f in @(Test-MspkiNdesCaDependency -Links @(Get-MspkiNdesCaLink) -Findings @($findings))) { [void]$findings.Add($f) }
                # FIX-6 (ruling B4-15): the templates each proven NDES asks for, read from its registry (administrator), against its CA's list.
                foreach ($f in @(Test-MspkiNdesTemplatePublication -Links @(Get-MspkiNdesCaLink) -Inventory $inventory -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork)) { [void]$findings.Add($f) }
            }
            catch {
                Write-MspkiLog -Level Error -Message ('NDES to CA review stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'NDES' -Role 'NDESEndpoint' `
                    -Target 'NDES to CA' -Sources 'Run' -Action 'tying each NDES to the CA it issues from' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:NdesCa' -Stopwatch $sw
            $inventory | Add-Member -NotePropertyName 'Leads'-NotePropertyValue @(Get-MspkiLead | ForEach-Object { ConvertTo-MspkiLeadExport -Lead $_ }) -Force
            $inventory | Add-Member -NotePropertyName 'LeadStatistics' -NotePropertyValue (Get-MspkiLeadStatistic) -Force
        }
        # LAB-5: the watch-list, last, so that no other stage takes a watched host for a PKI host. It runs even when discovery stopped.
        # (FIX-9, L5-G3: the one exception is the NDES stage, which may let a listed SCEP address confirm a host its own evidence names.)
        if (@($WatchAddress | Where-Object { $_ }).Count -gt 0) {
            $sw = Start-MspkiStageTimer -Stage 'Probe:WatchList'
            try {
                $watch = Invoke-MspkiWatchListAnalysis -Address @($WatchAddress) -Thresholds $thresholds -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork
                foreach ($f in $watch.Findings) { [void]$findings.Add($f) }
                if ($null -ne $inventory) { $inventory | Add-Member -NotePropertyName 'WatchList' -NotePropertyValue ([pscustomobject][ordered]@{ Rows = @($watch.Rows); Counts = $watch.Counts }) -Force }
                Write-MspkiLog -Message ('Watch-list: {0} address(es), {1} refused, {2} passing, {3} warning, {4} failing, {5} unreadable.' -f $watch.Counts.Addresses, $watch.Counts.Refused, $watch.Counts.Passing, $watch.Counts.Warning, $watch.Counts.Failing, $watch.Counts.Unreadable)
            }
            catch [System.OperationCanceledException] { throw }
            catch {
                Write-MspkiLog -Level Error -Message ('Watch-list stopped: {0}' -f $_.Exception.Message)
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Identity' -Role 'Run' `
                    -Target 'Watch-list' -Sources 'User:WatchAddress' -Action 'reading the certificates of the watched addresses' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Probe:WatchList' -Stopwatch $sw
        }
        # PQC-1: Quantum Readiness, last, from what the run already read (docs/PQC-DESIGN.md). It sends nothing new except one global catalog
        # search for the PKI hosts' operating systems (PQ-10), and it never changes the score or the exit code (D53).
        if ($null -ne $d -and $null -ne $inventory) {
            $sw = Start-MspkiStageTimer -Stage 'Analysis:QuantumReadiness'
            try {
                $qr = Invoke-MspkiQuantumReadinessAnalysis -Discovery $d -Findings @($findings) -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork
                foreach ($f in $qr.Findings) { [void]$findings.Add($f) }
                $inventory | Add-Member -NotePropertyName 'QuantumReadiness' -NotePropertyValue $qr.Model -Force
                Write-MspkiLog -Message ('Quantum readiness: {0}; {1} item(s), {2} finding(s).' -f $qr.Model.Stage.Text, $qr.Model.Counts.Items, @($qr.Findings).Count)
            }
            catch [System.OperationCanceledException] { throw }
            catch {
                Write-MspkiLog -Level Error -Message ('Quantum readiness stopped: {0} | {1}' -f $_.Exception.Message, (($_.ScriptStackTrace -split "`r?`n" | Select-Object -First 3) -join ' <- '))
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'QuantumReadiness' -Role 'Run' `
                    -Target 'Quantum readiness' -Sources @('Analysis:QuantumReadiness') -Action 'building the Quantum Readiness section' -Stage 'Run'))
            }
            Add-MspkiStageTiming -Stage 'Analysis:QuantumReadiness' -Stopwatch $sw
        }
        if (Test-MspkiCancelled) { throw (New-Object System.OperationCanceledException('The run was cancelled.')) }
        $completed = $true
    }
    catch [System.OperationCanceledException] {
        Write-MspkiLog -Level Warning -Message 'The run was cancelled by the user; the results are incomplete.'
        [void]$findings.Add((New-MspkiFinding -Category 'Run' -Role 'Run' -Target 'Run' -Status 'Information' -StatusCode 'NOT_APPLICABLE' `
            -Confidence 'Confirmed' -Sources 'Run' -Stage 'Run' -Scope 'Local' `
            -Message 'The run was cancelled before it finished. Stages that had not run are missing and the stage that was running is incomplete, so these results are partial.'))
    }
    finally {
        # Also runs on Ctrl+C, so a partial results.json is still written.
        Restore-MspkiClientTlsProtocol -State $tlsState
        Complete-MspkiRun -Completed $completed
        # FIX-6 (AUDIT-6B ruling G1-1): one finding per LDAP object read through two spellings of its address. Never stops the run.
        try { $nMerged = Merge-MspkiLdapObjectFinding -Findings $findings; if ($nMerged -gt 0) { Write-MspkiLog -Message ('{0} finding(s) about an LDAP object already reported through another spelling of its address were merged.' -f $nMerged) } }
        catch { Write-MspkiLog -Level Warning -Message ('LDAP object findings not merged: {0}' -f $_.Exception.Message) }
        $exitCode = Get-MspkiExitCode -Findings @($findings) -Incomplete:(-not $completed)
        # "Probable causes and next steps" for every non-passing finding (docs/KNOWLEDGE-SOURCES.md). A failure here never stops the run.
        $nDiag = Add-MspkiFindingDiagnosis -Findings @($findings)
        Write-MspkiLog -Message ('Probable causes and next steps added to {0} finding(s).' -f $nDiag)
        # FIX-3 D2: the ids of the proven fix scripts that apply to each finding (REQUIREMENTS FS-01). Data only: nothing is run.
        $nFix = Add-MspkiFindingFixScript -Findings @($findings)
        Write-MspkiLog -Message ('Fix scripts linked to {0} finding(s).' -f $nFix)
        # A deterministic Key per finding (category, code, rule, target), so the window can compare two runs. Never stops the run.
        try { [void](Set-MspkiFindingKey -Findings @($findings)) } catch { Write-MspkiLog -Level Warning -Message ('Finding keys not set: {0}' -f $_.Exception.Message) }
        # Which CA publishes which template (REQUIREMENTS CT-01 to CT-04), built after the keys so that it links findings by Id and Key.
        if ($null -ne $inventory) {
            try {
                $matrix = Get-MspkiTemplateMatrix -Inventory $inventory -Findings @($findings)
                $inventory | Add-Member -NotePropertyName 'TemplateMatrix' -NotePropertyValue $matrix -Force
                Write-MspkiLog -Message ('Template matrix: {0} template(s) x {1} CA(s); {2} published on no CA, {3} CA(s) publish nothing, {4} AD/CA disagreement(s).' -f $matrix.Counts.Templates, $matrix.Counts.CAs, $matrix.Counts.PublishedNowhere, $matrix.Counts.CAsPublishingNothing, $matrix.Counts.Disagreements)
            }
            catch { Write-MspkiLog -Level Warning -Message ('Template matrix not built: {0}' -f $_.Exception.Message) }
            # Every CA under the CA that signed it, one hierarchy per root (GUI-1, SCENARIOS B2-01). Pure; never stops the run.
            try {
                $hier = Get-MspkiCaHierarchy -Inventory $inventory
                $inventory | Add-Member -NotePropertyName 'Hierarchy' -NotePropertyValue $hier -Force
                Write-MspkiLog -Message ('CA hierarchy: {0} hierarchy(ies), {1} CA(s), {2} offline root(s).' -f $hier.Counts.Hierarchies, $hier.Counts.CAs, $hier.Counts.OfflineRoots)
            }
            catch { Write-MspkiLog -Level Warning -Message ('CA hierarchy not built: {0}' -f $_.Exception.Message) }
        }
        $graph = $null
        try {
            if ($null -ne $inventory) { Add-MspkiInventoryToEntityGraph -Inventory $inventory }
            Add-MspkiFindingEntityLink -Findings @($findings)
            $graph = Get-MspkiEntityGraphExport
            Write-MspkiLog -Message ('Entity graph: {0} entities, {1} observations ({2} expected but missing), {3} relations.' -f $graph.Counts.Entities, $graph.Counts.Observations, $graph.Counts.ExpectedMissing, $graph.Counts.Relations)
        }
        catch { Write-MspkiLog -Level Error -Message ('Entity graph stopped: {0} | {1}' -f $_.Exception.Message, (($_.ScriptStackTrace -split "`r?`n" | Select-Object -First 4) -join ' <- ')) }
        # FIX-5 C1 (parity PW-3, PW-4, PW-6): the addresses of the run with their layer results, and this computer's certificates. Pure.
        if ($null -ne $inventory) {
            try {
                $ept = Get-MspkiEndpointTable -Inventory $inventory -Findings @($findings)
                $inventory | Add-Member -NotePropertyName 'EndpointTable' -NotePropertyValue $ept -Force
                Write-MspkiLog -Message ('Addresses: {0} in all, {1} contacted, {2} not contacted, {3} failing.' -f $ept.Counts.Addresses, $ept.Counts.Contacted, $ept.Counts.NotContacted, $ept.Counts.Failing)
            }
            catch { Write-MspkiLog -Level Warning -Message ('Address list not built: {0}' -f $_.Exception.Message) }
            try {
                $lcl = Get-MspkiLocalCertificateList -Graph $graph
                $inventory | Add-Member -NotePropertyName 'LocalCertificates' -NotePropertyValue $lcl -Force
                Write-MspkiLog -Message ('This computer: {0} certificate(s) from the forest''s PKI, {1} expired, {2} expiring within 30 days.' -f $lcl.Counts.Certificates, $lcl.Counts.Expired, $lcl.Counts.Expiring30)
            }
            catch { Write-MspkiLog -Level Warning -Message ('Local certificate list not built: {0}' -f $_.Exception.Message) }
            # BUILD-3 F3: decommission readiness of the CAs of the run (read-only, from the data above).
            try {
                $dr = Get-MspkiDecommissionReadiness -Inventory $inventory -Findings @($findings) -CAName @($DecommissionCA)
                $inventory | Add-Member -NotePropertyName 'DecommissionReadiness' -NotePropertyValue $dr -Force
                Write-MspkiLog -Message ('Decommission readiness: {0}' -f ((@($dr.CAs) | ForEach-Object { '{0} {1}' -f $_.CA, $_.Verdict }) -join '; '))
            }
            catch { Write-MspkiLog -Level Warning -Message ('Decommission readiness not built: {0}' -f $_.Exception.Message) }
            # NIGHT-2 (MIG-1): the Migration Planner, only when asked for (-MigrationPlan). Pure, from the data above; its results are not
            # findings, so they never change the PKI score or the exit code. Its runbook commands are text: nothing here runs them.
            if ($MigrationPlan) {
                try {
                    $mres = [pscustomobject]@{ RunInfo = [pscustomobject]$runInfo; Inventory = $inventory; Graph = $graph; Findings = @($findings) }
                    # MIG-2 (D66): the administrator-only role reads on the server to move and on its publishing share hosts, only here.
                    try {
                        $mr = Invoke-MspkiMigrationRoleRead -Results $mres -Server $MigrationPlan -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork
                        $inventory | Add-Member -NotePropertyName 'MigrationReads' -NotePropertyValue @($mr.Reads) -Force
                        $inventory | Add-Member -NotePropertyName 'MigrationIis' -NotePropertyValue @($mr.Iis) -Force
                    }
                    catch { Write-MspkiLog -Level Warning -Message ('Migration role reads not made: {0}' -f $_.Exception.Message) }
                    # MIG-3 (D82): a results file made on the offline root itself, read-only evidence for that root only (never a finding or a script).
            $ore = $null
            if ($MigrationOfflineRootEvidence) {
                $ore = Import-MspkiOfflineRootEvidence -Path $MigrationOfflineRootEvidence -Results $mres
                Write-MspkiLog -Message ('Offline-root evidence {0}: {1}. {2}{3}' -f $ore.File, $ore.State, $ore.Reason, $(if ([string]$ore.State -eq 'Accepted') { ' ' + $ore.Limit } else { '' }))
            }
            $mp = New-MspkiMigrationPlan -Results $mres -Server $MigrationPlan -TargetHost $MigrationTarget -TargetOS $MigrationTargetOS -OfflineRootEvidence $ore
                    $inventory | Add-Member -NotePropertyName 'MigrationPlan' -NotePropertyValue $mp -Force
                    $cmp = $null
                    if ($MigrationBefore) {
                        # C4-10: a bad "before" file is said in the plan; it never costs the plan.
                        $bf = Compare-MspkiMigrationBeforeFile -Path $MigrationBefore -Plan $mp -Results $mres
                        $mp.BeforeFile = $bf.Note; $cmp = $bf.Comparison
                        Write-MspkiLog -Message ('Migration comparison: {0}' -f $bf.Note.Reason)
                        if ($null -ne $cmp) { $inventory | Add-Member -NotePropertyName 'MigrationComparison' -NotePropertyValue @($bf.PerCa) -Force }
                    }
                    $mf = @(Write-MspkiMigrationExport -Folder $folder -Plan $mp -Comparison $cmp)
                    Write-MspkiLog -Message ('Migration plan for {0}: {1}. Wrote {2}.' -f $mp.Subject.Label, ((@($mp.Plans | ForEach-Object { '{0} {1}' -f $_.CA, $_.Verdict.OverallText })) -join '; '), ((@($mf | ForEach-Object { Split-Path -Leaf $_ })) -join ', '))
                }
                catch {
                    $inventory | Add-Member -NotePropertyName 'MigrationPlan' -NotePropertyValue ([pscustomobject]@{ Kind = 'MspkiMigrationPlan'; Error = $_.Exception.Message }) -Force
                    Write-MspkiLog -Level Warning -Message ('Migration plan not built: {0}' -f $_.Exception.Message)
                }
            }
            # PW-1: the CA certificates this run read (public part only) as .cer files beside results.json, listed in Inventory.CaCertificateFiles.
            try {
                $cf = New-Object System.Collections.ArrayList
                if ($null -ne $d -and $null -ne $d.PSObject.Properties['Certificates'] -and $d.Certificates -is [hashtable]) {
                    foreach ($c in @($inventory.CACertificates | Where-Object { $_ -and $_.Thumbprint })) {
                        $tp = [string]$c.Thumbprint
                        if (-not $d.Certificates.ContainsKey($tp) -or $null -eq $d.Certificates[$tp]) { continue }
                        $cn = ''; try { $cn = $d.Certificates[$tp].GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false) } catch { $cn = '' }
                        $nm = $(if ($c.CAName) { [string]$c.CAName } elseif ($cn) { $cn } else { 'ca' }) -replace '[^A-Za-z0-9._-]', '-'
                        $file = Get-MspkiCertificateFileName -Folder $folder -Name $nm -Thumbprint $tp
                        Write-MspkiOutputCertificate -Path (Join-Path $folder $file) -Certificate $d.Certificates[$tp]
                        [void]$cf.Add([pscustomobject][ordered]@{ Thumbprint = $tp; CAName = [string]$c.CAName; File = $file })
                    }
                }
                $inventory | Add-Member -NotePropertyName 'CaCertificateFiles' -NotePropertyValue @($cf) -Force
                if ($cf.Count -gt 0) { Write-MspkiLog -Message ('Wrote {0} CA certificate file(s) (public part only).' -f $cf.Count) }
            }
            catch { Write-MspkiLog -Level Warning -Message ('CA certificate files not written: {0}' -f $_.Exception.Message) }
        }
        $writeJson = {
            try {
                [void](Export-MspkiJson -Path $resultsPath -RunInfo ([pscustomobject]$runInfo) -Inventory $inventory `
                    -Findings @($findings) -ExitCode $exitCode -Graph $graph)
                Write-MspkiLog -Message ('Wrote {0} ({1} findings), exit code {2}.' -f $resultsPath, $findings.Count, $exitCode)
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Could not write results.json: {0}' -f $_.Exception.Message)
                return (New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' -Target 'results.json' -Sources 'Run' -Action 'writing results.json' -Stage 'Report')
            }
        }
        $notWritten = & $writeJson
        if ($null -ne $notWritten) {
            # A full disk, for example. The result is still returned and shown; its file is not there, so no path to it is given.
            [void]$findings.Add($notWritten)
            [void](Add-MspkiFindingDiagnosis -Findings @($findings))
            $exitCode = Get-MspkiExitCode -Findings @($findings) -Incomplete:(-not $completed)
        }
        # Reports are written after results.json so the data is safe even if a reporter fails; a reporter failure
        # becomes a finding, which can change the exit code, so results.json is then written again.
        $rep = $null
        try { $rep = Write-MspkiRunReport -Folder $folder -RunInfo ([pscustomobject]$runInfo) -Inventory $inventory -Findings @($findings) -ExitCode $exitCode }
        catch { Write-MspkiLog -Level Error -Message ('Reports stopped: {0}' -f $_.Exception.Message) }
        if ($null -ne $rep) {
            $csvPath = $rep.CsvPath; $reportPath = $rep.HtmlPath
            if ($rep.Errors.Count -gt 0) {
                foreach ($f in $rep.Errors) { [void]$findings.Add($f) }
                [void](Add-MspkiFindingDiagnosis -Findings @($findings))
                try { [void](Set-MspkiFindingKey -Findings @($findings)) } catch { Write-MspkiLog -Level Warning -Message ('Finding keys not set: {0}' -f $_.Exception.Message) }
                $exitCode = Get-MspkiExitCode -Findings @($findings) -Incomplete:(-not $completed)
                $notWritten = & $writeJson
            }
        }
    }
    if ($null -ne $notWritten) { $resultsPath = '' }
    Set-MspkiRunControl -Control $null
    Restore-MspkiCulture -Before $userCulture
    return [pscustomobject][ordered]@{
        OutputFolder = $folder
        ResultsPath  = $resultsPath
        CsvPath      = $csvPath
        ReportPath   = $reportPath
        ExitCode     = $exitCode
        Findings     = @($findings)
        Inventory    = $inventory
        RunInfo      = [pscustomobject]$runInfo
    }
}
