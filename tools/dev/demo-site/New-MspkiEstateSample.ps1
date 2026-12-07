<#
.SYNOPSIS
DEVELOPER-ONLY (tools\dev, never shipped, never referenced by the product). Writes an estate sample for the "CAs and templates" page: a
results.json with two hierarchies (one under an offline standalone root), a template and CA matrix with every cell state, and
issued-certificate data, all in the demo world's fictional names (docs\DEMO-WORLD.md).

.DESCRIPTION
Step 1 runs the real engine against the simulated world (Invoke-MspkiScenario.ps1, scenario mixed-sample by default), unless -BaseResults
names a results.json to start from. Step 2 (EstateSample.ps1) adds the second hierarchy, the matrix columns and rows and the issued rows.
FIX-5 D1: by default the result is an ENGINE RUN of the simulated world (scenario two-hierarchies, which holds the second hierarchy, its
templates, issued rows and two faults with offerable fix scripts). The scale and state variants stay DERIVED (additions by hand, summarised
with the product's own functions). The public demo site does not use either. Everything is written under out\ (anything else is refused).

.EXAMPLE
powershell -NoProfile -File tools\dev\demo-site\New-MspkiEstateSample.ps1
Writes out\estate-sample\estate\results.json (3 extra templates, about 1,800 issued rows).

.EXAMPLE
powershell -NoProfile -File tools\dev\demo-site\New-MspkiEstateSample.ps1 -Name large -ExtraTemplates 460 -ExtraCas 16 -IssuedRows 50000 -IssuedState Capped
A 500-template, 20-CA estate with a capped 50,000-row list, for the scale checks.
#>
[CmdletBinding()]
param(
    [string]$Output = '',
    [string]$Name = 'estate',
    [string]$Scenario = 'mixed-sample',
    [string]$BaseResults = '',
    [int]$ExtraTemplates = 0,
    [int]$ExtraCas = 0,
    [int]$IssuedRows = 1800,
    [ValidateSet('Read', 'Capped', 'Partial', 'ComponentMissing', 'Denied', 'NotRequested')][string]$IssuedState = 'Read'
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path (Split-Path (Split-Path $here))
if (-not $Output) { $Output = Join-Path $repo 'out\estate-sample' }
$outFull = [System.IO.Path]::GetFullPath($Output)
$outRoot = [System.IO.Path]::GetFullPath((Join-Path $repo 'out')) + '\'
if (-not ($outFull + '\').StartsWith($outRoot, [StringComparison]::OrdinalIgnoreCase)) { throw ('The sample is written only under {0}' -f $outRoot) }
if ($Name -notmatch '^[A-Za-z0-9-]+$') { throw 'The sample name may hold letters, digits and hyphens only.' }

# FIX-5 D1: by default the sample IS an engine run: the simulated world holds the second hierarchy itself (New-MspkiEstateWorld.ps1,
# scenario tools\dev\demo-site\estate\two-hierarchies.json), so every CA, template, issued row and finding comes from the analysers. Only
# the scale and state variants (-ExtraTemplates, -ExtraCas, -IssuedRows other than the default, -IssuedState other than Read, or a
# -BaseResults or -Scenario of your own) still add DERIVED parts with EstateSample.ps1, and say so.
$derived = ($ExtraTemplates -gt 0 -or $ExtraCas -gt 0 -or $IssuedState -ne 'Read' -or $BaseResults -or $Scenario -ne 'mixed-sample' -or $PSBoundParameters.ContainsKey('IssuedRows'))
if (-not $derived) {
    $engOut = Join-Path $outFull 'engine'
    & (Join-Path $here 'Invoke-MspkiScenario.ps1') -ScenarioPath (Join-Path $here 'estate\two-hierarchies.json') -ExtraPki (Join-Path $here 'estate\pki') -IncludeIssuedCertificates -Output $engOut | Out-Null
    $run = Split-Path -Parent (@(Get-ChildItem -LiteralPath (Join-Path $engOut 'two-hierarchies') -Recurse -Filter 'results.json' | Select-Object -First 1)[0].FullName)
    $folder = Join-Path $outFull $Name
    if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force }
    Copy-Item -LiteralPath $run -Destination $folder -Recurse
    Write-Output ('Estate sample (engine run of the simulated world, scenario two-hierarchies): {0}' -f (Join-Path $folder 'results.json'))
    return
}
if (-not $BaseResults) {
    $baseOut = Join-Path $outFull 'base'
    & (Join-Path $here 'Invoke-MspkiScenario.ps1') -Scenario $Scenario -Output $baseOut | Out-Null
    $BaseResults = @(Get-ChildItem -LiteralPath (Join-Path $baseOut $Scenario) -Recurse -Filter 'results.json' | Select-Object -First 1)[0].FullName
}
Import-Module (Join-Path $repo 'src\MspkiHealthCheck.psd1') -Force
. (Join-Path $here 'EstateSample.ps1')
$doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText($BaseResults, [System.Text.Encoding]::UTF8))
$world = $(if ([string]$doc.RunInfo.Forest -like '*example.test') { 'Example' } else { 'Alcyone' })
$folder = Join-Path $outFull $Name
if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force }
[void][System.IO.Directory]::CreateDirectory($folder)
$doc = Add-MspkiEstateSample -Document $doc -World $world -ExtraTemplates $ExtraTemplates -ExtraCas $ExtraCas -IssuedRows $IssuedRows -IssuedState $IssuedState -Folder $folder -Certificates
$utf8 = New-Object System.Text.UTF8Encoding($false)
$path = Join-Path $folder 'results.json'
[System.IO.File]::WriteAllText($path, ($doc | ConvertTo-Json -Depth 40 -Compress), $utf8)
$csv = & (Get-Module MspkiHealthCheck) { param($m) ConvertTo-MspkiTemplateMatrixCsv -Matrix $m } $doc.Inventory.TemplateMatrix
[System.IO.File]::WriteAllText((Join-Path $folder 'template-matrix.csv'), $csv, (New-Object System.Text.UTF8Encoding($true)))
$h = $doc.Inventory.Hierarchy
Write-Output ('Estate sample ({0}): {1} hierarchies, {2} CAs, {3} templates x {4} CAs, issued state {5}.' -f $world, $h.Counts.Hierarchies, $h.Counts.CAs, $doc.Inventory.TemplateMatrix.Counts.Templates, $doc.Inventory.TemplateMatrix.Counts.CAs, $IssuedState)
Write-Output $path
