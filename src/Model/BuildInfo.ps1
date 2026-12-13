# Which build of the tool this is (NIGHT-5 A2). One reader of the release stamp, used by the engine (results.json, the reports, the CSV
# and JSON exports, run.log) and by the window (title bar, Ctrl+K About), so that every place names the same version.

function Get-MspkiBuildInfo {
    <#
    .SYNOPSIS
    Which build of the tool this is: a release zip carries src\BuildInfo.psd1 (written by the release script: Version, Commit, Built), read
    as DATA with Import-PowerShellDataFile; a copy without it is a development copy of -ModuleVersion. Never fails. Pure but for the read.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$SrcRoot, [AllowEmptyString()][string]$ModuleVersion = '')
    $b = [pscustomobject]@{ Version = $ModuleVersion; Commit = ''; Built = ''; Release = $false }
    $p = $(if ($SrcRoot) { Join-Path $SrcRoot 'BuildInfo.psd1' } else { '' })
    if ($p -and (Test-Path -LiteralPath $p -PathType Leaf)) {
        try {
            $d = Import-PowerShellDataFile -LiteralPath $p
            if ($d.Version -match '^[0-9A-Za-z.\-]{1,40}$') { $b.Version = [string]$d.Version; $b.Release = $true }
            if ($d.Commit -match '^[0-9a-f]{7,40}$') { $b.Commit = [string]$d.Commit }
            if ($d.Built -match '^\d{4}-\d{2}-\d{2}$') { $b.Built = [string]$d.Built }
        }
        catch { }
    }
    return $b
}