# Small per-run state of the window: which read-only checks the user has marked as checked. It is kept in gui-state.json next to the run's
# results.json, and only when that run folder is inside the output folder (out\). A results file anywhere else keeps the marks in memory
# for as long as the window is open. This file is the only place of the window that writes such a file; every write goes through
# Test-MspkiGuiPathInside (tests\GuiState.Tests.ps1, tests\Hygiene.Tests.ps1).

$script:MspkiGuiStateFileName = 'gui-state.json'

function Test-MspkiGuiPathInside {
    <#
    .SYNOPSIS
    True when Path is strictly inside Root (both made absolute first, so ".." cannot climb out).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$Root)
    $p = [System.IO.Path]::GetFullPath($Path).TrimEnd('\') + '\'
    $r = [System.IO.Path]::GetFullPath($Root).TrimEnd('\') + '\'
    return ($p.Length -gt $r.Length -and $p.StartsWith($r, [System.StringComparison]::OrdinalIgnoreCase))
}

function Get-MspkiGuiStatePath {
    <#
    .SYNOPSIS
    Where the marks of a results file are kept: gui-state.json in the folder of results.json, or '' when that folder is not inside the output folder.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$ResultsPath, [Parameter(Mandatory = $true)][string]$AllowedRoot)
    if (-not $ResultsPath) { return '' }
    $folder = Split-Path -Parent ([System.IO.Path]::GetFullPath($ResultsPath))
    if (-not (Test-MspkiGuiPathInside -Path $folder -Root $AllowedRoot)) { return '' }
    return (Join-Path $folder $script:MspkiGuiStateFileName)
}

function New-MspkiGuiCheckState {
    <#
    .SYNOPSIS
    The marks of one run, read from its gui-state.json when there is one. Note says where they are kept, in words.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$ResultsPath = '', [Parameter(Mandatory = $true)][string]$AllowedRoot)
    $path = Get-MspkiGuiStatePath -ResultsPath $ResultsPath -AllowedRoot $AllowedRoot
    $st = [pscustomobject]@{ Path = $path; Checked = @{}; Note = ''; SaveError = '' }
    if ($path) {
        $st.Note = 'Your checked marks are kept with this run (gui-state.json in its folder).'
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            try {
                $j = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8))
                if ($null -ne $j -and $null -ne $j.Checked) {
                    foreach ($pr in @($j.Checked.PSObject.Properties)) { $st.Checked[[string]$pr.Name] = @(@($pr.Value) | Where-Object { $_ } | ForEach-Object { [string]$_ }) }
                }
            }
            catch { $st.SaveError = 'The saved marks could not be read; they start empty.' }
        }
    }
    else { $st.Note = 'Checked marks last until the window closes: this results file is outside the output folder, so nothing is saved next to it.' }
    return $st
}

function Get-MspkiGuiCheckedKey {
    <#
    .SYNOPSIS
    The keys ("<cause>:<check>") of the checks marked as done for a finding.
    #>
    [CmdletBinding()]
    param([AllowNull()]$State, [Parameter(Mandatory = $true)][string]$FindingId)
    if ($null -eq $State -or -not $State.Checked.ContainsKey($FindingId)) { return @() }
    return @($State.Checked[$FindingId])
}

function Save-MspkiGuiCheckState {
    <#
    .SYNOPSIS
    Writes the marks next to the run's results.json (gui-state.json). Refuses any path that is not inside -AllowedRoot; returns whether
    it was written. A write failure is kept in SaveError and never stops the window.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$State, [Parameter(Mandatory = $true)][string]$AllowedRoot)
    if (-not $State.Path) { return $false }
    if (-not (Test-MspkiGuiPathInside -Path $State.Path -Root $AllowedRoot)) { return $false }
    try {
        $o = [ordered]@{}
        foreach ($k in @($State.Checked.Keys | Sort-Object)) { if (@($State.Checked[$k]).Count -gt 0) { $o[$k] = @($State.Checked[$k] | Sort-Object) } }
        $doc = [ordered]@{ Format = 1; Checked = $o }
        [System.IO.File]::WriteAllText($State.Path, ($doc | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
        $State.SaveError = ''
        return $true
    }
    catch { $State.SaveError = $_.Exception.Message; return $false }
}

function Switch-MspkiGuiCheckedKey {
    <#
    .SYNOPSIS
    Marks a check as done, or takes the mark back, and saves the marks when they are kept on disk. Returns the new state of the mark.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$State, [Parameter(Mandatory = $true)][string]$FindingId, [Parameter(Mandatory = $true)][string]$Key, [Parameter(Mandatory = $true)][string]$AllowedRoot)
    $cur = @(Get-MspkiGuiCheckedKey -State $State -FindingId $FindingId)
    $on = ($cur -notcontains $Key)
    if ($on) { $State.Checked[$FindingId] = @($cur + $Key) }
    else { $State.Checked[$FindingId] = @($cur | Where-Object { $_ -ne $Key }) }
    [void](Save-MspkiGuiCheckState -State $State -AllowedRoot $AllowedRoot)
    return $on
}

function Get-MspkiGuiMapExportPath {
    <#
    .SYNOPSIS
    Where "Export image" writes the map: the run's own folder when it is inside the output folder (out\), otherwise the output folder itself.
    Returns '' when the result would not be strictly inside the output folder.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$RunFolder, [Parameter(Mandatory = $true)][string]$AllowedRoot, [datetime]$Now = [datetime]::Now)
    $target = $(if ($RunFolder -and (Test-MspkiGuiPathInside -Path $RunFolder -Root $AllowedRoot)) { $RunFolder } else { $AllowedRoot })
    $path = Join-Path $target ('discovery-map-{0}.png' -f $Now.ToString('yyyyMMdd-HHmmss'))
    if (-not (Test-MspkiGuiPathInside -Path $path -Root $AllowedRoot)) { return '' }
    return $path
}

function Export-MspkiGuiMapPng {
    <#
    .SYNOPSIS
    Saves the whole Discovery map (every object, not only the part in view) as a PNG at twice the screen size, under the output folder only
    (Get-MspkiGuiMapExportPath). Says where it went in a toast; nothing else is written.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $cv = $g.MapPageCanvas
    if ($null -eq $cv -or $null -eq $g.Data) { return '' }
    $path = Get-MspkiGuiMapExportPath -RunFolder ([string]$g.Data.OutputFolder) -AllowedRoot $g.OutputRoot
    if (-not $path) { [void](Show-MspkiGuiToast -Text 'The map can only be saved inside the output folder, and that is not possible for this run.' -Tone Warn); return '' }
    try {
        $folder = Split-Path -Parent $path
        if (-not (Test-Path -LiteralPath $folder -PathType Container)) { [void][System.IO.Directory]::CreateDirectory($folder) }
        $scale = [math]::Min(2.0, 8000.0 / [math]::Max($cv.Width, $cv.Height))
        $w = [int][math]::Ceiling($cv.Width * $scale); $h = [int][math]::Ceiling($cv.Height * $scale)
        $dv = New-Object System.Windows.Media.DrawingVisual
        $dc = $dv.RenderOpen()
        $dc.DrawRectangle($g.Window.FindResource('B.Card'), $null, (New-Object System.Windows.Rect(0, 0, $w, $h)))
        $vb = New-Object System.Windows.Media.VisualBrush($cv)
        $vb.ViewboxUnits = 'Absolute'; $vb.Viewbox = New-Object System.Windows.Rect(0, 0, $cv.Width, $cv.Height); $vb.Stretch = 'Fill'
        $dc.DrawRectangle($vb, $null, (New-Object System.Windows.Rect(0, 0, $w, $h)))
        $dc.Close()
        $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($w, $h, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
        $rtb.Render($dv)
        $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
        $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
        $fs = [System.IO.File]::Create($path)
        try { $enc.Save($fs) } finally { $fs.Dispose() }
        [void](Show-MspkiGuiToast -Title 'Map saved' -Text ('{0} is in {1}' -f (Split-Path -Leaf $path), $folder) -Tone Good)
        return $path
    }
    catch {
        [void](Show-MspkiGuiToast -Title 'The map was not saved' -Text $_.Exception.Message -Tone Bad)
        return ''
    }
}

function Save-MspkiGuiSettings {
    <#
    .SYNOPSIS
    Writes the window settings to gui-settings.json in the output folder. Refuses any other place; keeps at most the last 20 celebrated runs.
    Returns whether it was written; a failure is kept in SaveError and never stops the window.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Settings, [Parameter(Mandatory = $true)][string]$AllowedRoot)
    if (-not $Settings.Path) { return $false }
    if (-not (Test-MspkiGuiPathInside -Path $Settings.Path -Root $AllowedRoot)) { return $false }
    try {
        $cel = @($Settings.Celebrated | Where-Object { $_ } | Select-Object -Last 20)
        # GUI-7 Priority 3a: the user's watch-list (addresses only; an address with a user name or password is never accepted into it).
        $watch = @()
        if ($null -ne $Settings.PSObject.Properties['WatchAddresses']) { $watch = @($Settings.WatchAddresses | Where-Object { $_ } | Select-Object -First 50) }
        # GUI-10: the stops of the learning path that are done (at most 20 keys).
        $learn = @()
        if ($null -ne $Settings.PSObject.Properties['LearnDone']) { $learn = @($Settings.LearnDone | Where-Object { $_ } | Select-Object -Unique | Select-Object -First 20) }
        $doc = [ordered]@{ Format = 1; TourDone = [bool]$Settings.TourDone; ExplainMode = [bool]$Settings.ExplainMode; Celebrated = [string[]]$cel; WatchAddresses = [string[]]$watch; LearnDone = [string[]]$learn }
        [void][System.IO.Directory]::CreateDirectory((Split-Path -Parent $Settings.Path))
        [System.IO.File]::WriteAllText($Settings.Path, ($doc | ConvertTo-Json -Depth 3), (New-Object System.Text.UTF8Encoding($false)))
        $Settings.SaveError = ''
        return $true
    }
    catch { $Settings.SaveError = $_.Exception.Message; return $false }
}

function Save-MspkiGuiExecutiveSummary {
    <#
    .SYNOPSIS
    Writes the executive summary page (GX10). Only an .html file inside -AllowedRoot (the output folder); returns whether it was written.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Html, [Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$AllowedRoot)
    if ([System.IO.Path]::GetExtension($Path) -ne '.html') { return $false }
    if (-not (Test-MspkiGuiPathInside -Path $Path -Root $AllowedRoot)) { return $false }
    try {
        [System.IO.File]::WriteAllText($Path, $Html, (New-Object System.Text.UTF8Encoding($false)))
        return $true
    }
    catch { return $false }
}

# GUI-2 Part B: "Save as file" of the fix-script screen. Text is written; nothing is opened or run.
function Save-MspkiGuiFixScript {
    <#
    .SYNOPSIS
    Writes the text of "Copy script" as a .ps1 file into <run folder>\fix-scripts (only under the output root; Get-MspkiGuiFixSavePath)
    and returns { Path; Error }. The file is written and nothing else: it is not opened, not unblocked and not run.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$View, [AllowEmptyString()][string]$OutputRoot, [AllowEmptyString()][string]$RunFolder)
    # FINISH-1 (owner decision D25): a removal script is saved only from a sheet that was built with the typed name of the CA (the confirmation in words).
    # A locked sheet holds no script text, and an empty text is never written.
    if (($null -ne $View.PSObject.Properties['Locked'] -and [bool]$View.Locked) -or [string]::IsNullOrWhiteSpace([string]$View.CopyScript)) {
        return [pscustomobject]@{ Path = ''; Error = 'the name of the CA has not been typed yet to confirm the retirement, so there is no script to save' }
    }
    $path = Get-MspkiGuiFixSavePath -OutputRoot $OutputRoot -RunFolder $RunFolder -FileName ([string]$View.FileName)
    if (-not $path) { return [pscustomobject]@{ Path = ''; Error = 'there is no output folder to save into' } }
    # Checked once more where it is written: a .ps1 file strictly inside the output root (as the window's other files are).
    if ([System.IO.Path]::GetExtension($path) -ne '.ps1' -or -not (Test-MspkiGuiPathInside -Path $path -Root $OutputRoot)) { return [pscustomobject]@{ Path = ''; Error = 'the path is not inside the output folder' } }
    try {
        [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($path))
        # UTF-8 with a byte order mark, so that Windows PowerShell 5.1 reads every character of the comment header as it was written.
        [System.IO.File]::WriteAllText($path, [string]$View.CopyScript, (New-Object System.Text.UTF8Encoding($true)))
        return [pscustomobject]@{ Path = $path; Error = '' }
    }
    catch { return [pscustomobject]@{ Path = ''; Error = [string]$_.Exception.Message } }
}
