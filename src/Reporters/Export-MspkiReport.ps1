# Writes the report files of a run (findings.csv, report.html) and regenerates them from a results.json.

function Write-MspkiRunReport {
    <#
    .SYNOPSIS
    Writes findings.csv and report.html into the run output folder. Each reporter runs in its own try/catch;
    a failure is logged and returned as an Error finding so that it is never silent.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [Parameter(Mandatory = $true)]$RunInfo,
        [AllowNull()]$Inventory = $null,
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [int]$ExitCode = 0,
        # D28 (FIX-7 V1-01): findings read from a results file (Export-MspkiReportFromResults): report.html prints no fix script.
        [switch]$SavedReport
    )
    $result = [pscustomobject]@{ CsvPath = ''; HtmlPath = ''; MatrixCsvPath = ''; Errors = (New-Object System.Collections.ArrayList) }
    $csv = Join-Path $Folder 'findings.csv'
    $html = Join-Path $Folder 'report.html'
    try {
        $result.CsvPath = Export-MspkiCsv -Path $csv -Findings $Findings -ToolVersion $RunInfo.ToolVersion
        Write-MspkiLog -Message ('Wrote {0}' -f $csv)
    }
    catch {
        Write-MspkiLog -Level Error -Message ('Could not write findings.csv: {0}' -f $_.Exception.Message)
        [void]$result.Errors.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' -Target 'findings.csv' `
            -Sources 'Run' -Action 'writing findings.csv' -Stage 'Report'))
    }
    # template-matrix.csv (REQUIREMENTS CT-04): only when the run built the matrix.
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['TemplateMatrix'] -and $null -ne $Inventory.TemplateMatrix) {
        $mcsv = Join-Path $Folder 'template-matrix.csv'
        try {
            Write-MspkiOutputFile -Path $mcsv -Content (Add-MspkiCsvToolVersion -Csv (ConvertTo-MspkiTemplateMatrixCsv -Matrix $Inventory.TemplateMatrix) -ToolVersion $RunInfo.ToolVersion) -Bom
            $result.MatrixCsvPath = $mcsv
            Write-MspkiLog -Message ('Wrote {0}' -f $mcsv)
        }
        catch {
            Write-MspkiLog -Level Error -Message ('Could not write template-matrix.csv: {0}' -f $_.Exception.Message)
            [void]$result.Errors.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' -Target 'template-matrix.csv' `
                -Sources 'Run' -Action 'writing template-matrix.csv' -Stage 'Report'))
        }
    }
    # FIX-5 C1 (PW-4, PW-6): endpoints.csv and local-certificates.csv, when the run built them.
    foreach ($x in @(@{ Name = 'endpoints.csv'; Prop = 'EndpointTable' }, @{ Name = 'local-certificates.csv'; Prop = 'LocalCertificates' })) {
        if ($null -eq $Inventory -or $null -eq $Inventory.PSObject.Properties[$x.Prop] -or $null -eq $Inventory.($x.Prop)) { continue }
        $p = Join-Path $Folder $x.Name
        try {
            $content = $(if ($x.Prop -eq 'EndpointTable') { ConvertTo-MspkiEndpointCsv -Table $Inventory.EndpointTable } else { ConvertTo-MspkiLocalCertificateCsv -List $Inventory.LocalCertificates })
            Write-MspkiOutputFile -Path $p -Content (Add-MspkiCsvToolVersion -Csv $content -ToolVersion $RunInfo.ToolVersion) -Bom
            Write-MspkiLog -Message ('Wrote {0}' -f $p)
        }
        catch {
            Write-MspkiLog -Level Error -Message ('Could not write {0}: {1}' -f $x.Name, $_.Exception.Message)
            [void]$result.Errors.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' -Target $x.Name -Sources 'Run' -Action ('writing ' + $x.Name) -Stage 'Report'))
        }
    }
    # BUILD-3 F3: decommission-readiness.csv, when the run built the readiness.
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['DecommissionReadiness'] -and $null -ne $Inventory.DecommissionReadiness) {
        $p = Join-Path $Folder 'decommission-readiness.csv'
        try { Write-MspkiOutputFile -Path $p -Content (Add-MspkiCsvToolVersion -Csv (ConvertTo-MspkiDecommissionCsv -Readiness $Inventory.DecommissionReadiness) -ToolVersion $RunInfo.ToolVersion) -Bom; Write-MspkiLog -Message ('Wrote {0}' -f $p) }
        catch {
            Write-MspkiLog -Level Error -Message ('Could not write decommission-readiness.csv: {0}' -f $_.Exception.Message)
            [void]$result.Errors.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' -Target 'decommission-readiness.csv' -Sources 'Run' -Action 'writing decommission-readiness.csv' -Stage 'Report'))
        }
    }
    # PQC-1 (design section 10): QuantumInventory.csv and .json, when the run built the Quantum Readiness section.
    $qm = Get-MspkiQuantumModel -Inventory $Inventory
    if ($null -ne $qm) {
        foreach ($x in @(@{ Name = 'QuantumInventory.csv'; Csv = $true }, @{ Name = 'QuantumInventory.json'; Csv = $false })) {
            $p = Join-Path $Folder $x.Name
            try {
                if ($x.Csv) { Write-MspkiOutputFile -Path $p -Content (Add-MspkiCsvToolVersion -Csv (ConvertTo-MspkiQuantumInventoryCsv -Model $qm) -ToolVersion $RunInfo.ToolVersion) -Bom }
                else { Write-MspkiOutputFile -Path $p -Content (ConvertTo-MspkiQuantumInventoryJson -Model $qm -RunInfo $RunInfo) }
                Write-MspkiLog -Message ('Wrote {0}' -f $p)
            }
            catch {
                Write-MspkiLog -Level Error -Message ('Could not write {0}: {1}' -f $x.Name, $_.Exception.Message)
                [void]$result.Errors.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' -Target $x.Name -Sources 'Run' -Action ('writing ' + $x.Name) -Stage 'Report'))
            }
        }
    }
    try {
        $result.HtmlPath = Export-MspkiHtml -Path $html -RunInfo $RunInfo -Inventory $Inventory -Findings $Findings -ExitCode $ExitCode -SavedReport:$SavedReport
        Write-MspkiLog -Message ('Wrote {0}' -f $html)
    }
    catch {
        Write-MspkiLog -Level Error -Message ('Could not write report.html: {0}' -f $_.Exception.Message)
        [void]$result.Errors.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'Run' -Role 'Run' -Target 'report.html' `
            -Sources 'Run' -Action 'writing report.html' -Stage 'Report'))
    }
    return $result
}

function Export-MspkiReportFromResults {
    <#
    .SYNOPSIS
    Builds findings.csv and report.html from an existing results.json (for example the sanitised demo data in
    tests\fixtures) without contacting anything.

    .PARAMETER ResultsPath
    A results.json written by this tool.

    .PARAMETER OutputFolder
    Folder for findings.csv and report.html. It is created if needed and is the only place written to.

    .EXAMPLE
    Export-MspkiReportFromResults -ResultsPath .\tests\fixtures\demo-results.json -OutputFolder .\out\demo
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$ResultsPath,
        [Parameter(Mandatory = $true)][string]$OutputFolder
    )
    $userCulture = Set-MspkiFixedCulture   # the same report on every computer (src\Model\Culture.ps1)
    try {
        $text = [System.IO.File]::ReadAllText([System.IO.Path]::GetFullPath($ResultsPath), [System.Text.Encoding]::UTF8)
        $j = ConvertFrom-MspkiResultsDocument -Document (ConvertFrom-MspkiJson -Text $text)
        $folder = Use-MspkiOutputFolder -Path $OutputFolder
        $findings = @($j.Findings)
        # D28 (FIX-7 V1-01): a results file is a read-only report: whatever it says was confirmed, no fix script is printed.
        $r = Write-MspkiRunReport -Folder $folder -RunInfo $j.RunInfo -Inventory $j.Inventory -Findings $findings -ExitCode ([int]$j.ExitCode) -SavedReport
    }
    finally { Restore-MspkiCulture -Before $userCulture }
    if ($r.Errors.Count -gt 0) { throw ('Report writing failed: {0}' -f (@($r.Errors | ForEach-Object { $_.Message }) -join '; ')) }
    return [pscustomobject][ordered]@{ OutputFolder = $folder; HtmlPath = $r.HtmlPath; CsvPath = $r.CsvPath; ExitCode = [int]$j.ExitCode; Findings = $findings.Count }
}
