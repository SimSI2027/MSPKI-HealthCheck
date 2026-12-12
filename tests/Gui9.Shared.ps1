# GUI-9: what the window tests of this session share. Dot-source it in BeforeAll, after TestHelpers.ps1.
#   Invoke-Gui9Sta        runs a window script in its own STA runspace with the suite's time limit, and closes what it left.
#   New-Gui9EstateFile    a results.json with something on every page: the example.test fixture, the estate sample (hierarchies,
#                         matrix, issued rows) and the Quantum Readiness model of the small post-quantum estate (as Gui8.Rubric uses).
#   $script:Gui9Open      the start of every window script: loads the window code and opens the results off-screen.
#   $script:Gui9Measure   helpers a window script dot-sources: colour mixing, "what is behind this text", contrast.

function Invoke-Gui9Sta {
    param([string]$Script, [object[]]$Arguments = @(), [int]$TimeoutSeconds = 900)
    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript($Script)
    foreach ($a in $Arguments) { [void]$ps.AddArgument($a) }
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps -TimeoutSeconds $TimeoutSeconds))
        if ($ps.Streams.Error.Count -gt 0) { throw ($ps.Streams.Error | ForEach-Object { $_.ToString() }) -join '; ' }
        return $out
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
}

function Save-Gui9Dump {
    # Developer aid: when the environment variable MSPKI_GUI9_DUMP names a folder, what a window script measured is written there as
    # JSON (the numbers behind a pass). Never set by the suite.
    param([Parameter(Mandatory = $true)][string]$Name, $Value)
    $to = [string]$env:MSPKI_GUI9_DUMP
    if (-not $to -or -not (Test-Path -LiteralPath $to)) { return }
    [System.IO.File]::WriteAllText((Join-Path $to ($Name + '.json')), ($Value | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
}

function New-Gui9EstateFile {
    param([Parameter(Mandatory = $true)][string]$Folder, [int]$IssuedRows = 40,
        # Changes the document before it is written (gets the document as its one argument).
        [scriptblock]$Change = $null)
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    . (Join-Path $PSScriptRoot 'Gui8.QuantumEstate.ps1')
    [void][System.IO.Directory]::CreateDirectory($Folder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $Folder -IssuedRows $IssuedRows
    $pq = & $script:Estate -StandardUser
    $doc.Inventory | Add-Member -NotePropertyName QuantumReadiness -NotePropertyValue (& $script:Analyze $pq).Model -Force
    $doc.Inventory.CACertificates = @(@($doc.Inventory.CACertificates) + @($pq.Discovery.Inventory.CACertificates | ForEach-Object { $_ | Select-Object -Property * -ExcludeProperty Certificate }))
    if ($null -ne $Change) { & $Change $doc }
    $runFile = Join-Path $Folder 'results.json'
    [System.IO.File]::WriteAllText($runFile, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    return $runFile
}

# What a normal user's run holds for every Enterprise CA: the CA-side settings were not read, and the finding names the right
# and the host. Use as New-Gui9EstateFile -Change $script:Gui9NeedsRights. The host names are long on purpose (a real estate's are).
$script:Gui9NeedsRights = {
    param($doc)
    $model = @($doc.Findings | Where-Object { [string]$_.Category -eq 'CA' })[0]
    $extra = New-Object System.Collections.ArrayList
    $services = @('NDES', 'CES', 'CEP', 'WebEnrollment', 'IntuneConnector')
    foreach ($ca in @($doc.Inventory.EnterpriseCAs)) {
        if ($null -eq $ca -or -not [string]$ca.Name) { continue }
        # The CA itself is healthy with notes (the state that carries the right): what the estate holds against it becomes a note.
        foreach ($own in @($doc.Findings | Where-Object { $null -ne $_ -and $services -notcontains [string]$_.Category -and ([string]$_.RelatedCA -eq [string]$ca.Name -or [string]$_.Target -eq [string]$ca.Name) })) {
            if ([string]$own.Status -notin @('Pass', 'Information')) { $own.Status = 'Information'; $own.Severity = 'None'; $own.StatusCode = 'OK' }
        }
        $longHost = '{0}.emea.corp.example.test' -f (([string]$ca.DnsHostName) -split '\.')[0]
        $f = $model | Select-Object -Property *
        $f.Id = 'GUI9-NR-' + [string]$ca.Name
        $f.Category = 'CA'; $f.Status = 'Skipped'; $f.Severity = 'None'; $f.StatusCode = 'PERMISSION_DENIED'; $f.Confidence = 'Confirmed'
        $f.Target = [string]$ca.Name; $f.RelatedCA = [string]$ca.Name
        $f.Message = ('Needs rights: the CA-side settings of {0} (auditing, policy flags) were not read: the CA host refused this account. Reading them needs local Administrators on {1}.' -f $ca.Name, $longHost)
        $f.Sources = @('CAHost:WMI:StdRegProv'); $f.Evidence = @(); $f.EntityIds = @()
        [void]$extra.Add($f)
    }
    $doc.Findings = @(@($doc.Findings) + $extra.ToArray())
}

# The start of a window script. Its caller passes: the src\Gui folder, the module path, the results file, the output folder.
# After it: $win (shown off-screen at 1360 x 860), $g, $ui, $settle.
$script:Gui9Open = {
    param($folder, $module, $results, $outRoot)
    Import-Module $module -Force
    . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
    Import-MspkiGuiAssembly
    function Set-MspkiGuiClipboard { param([string]$Text) return $true }
    $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $results
    $g = $script:MspkiGui; $ui = $g.Ui
    $g.MapSync = $true
    $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
    $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
    # Developer aid (see Save-Gui9Dump): a line per step with the time since the window opened, written as the script goes.
    $gui9Clock = [System.Diagnostics.Stopwatch]::StartNew()
    $mark = {
        param([string]$what)
        $to = [string]$env:MSPKI_GUI9_DUMP
        if ($to -and (Test-Path -LiteralPath $to)) { [System.IO.File]::AppendAllText((Join-Path $to 'progress.txt'), ('{0,8} ms  {1}' -f $gui9Clock.ElapsedMilliseconds, $what) + "`r`n") }
    }
    & $settle
    & $mark 'window open'
}.ToString()

# Measuring helpers for a window script (the same way Gui8.Rubric measures): $hex, $mix, $behind (the solid colour behind an
# element, see-through layers blended; $null when a gradient or a picture is in the way) and $ratioOf (text brush on what is behind).
$script:Gui9Measure = {
    $hex = { param($c) '#{0:X2}{1:X2}{2:X2}' -f $c.R, $c.G, $c.B }
    $mix = { param($over, [double]$a, $under) [System.Windows.Media.Color]::FromRgb([byte][math]::Round($over.R * $a + $under.R * (1 - $a)), [byte][math]::Round($over.G * $a + $under.G * (1 - $a)), [byte][math]::Round($over.B * $a + $under.B * (1 - $a))) }
    $behind = {
        param($el)
        $layers = New-Object System.Collections.ArrayList
        $opacity = 1.0
        $p = $el
        $solid = $false
        while ($null -ne $p) {
            if ($p -is [System.Windows.UIElement]) { $opacity *= [double]$p.Opacity }
            if (-not [object]::ReferenceEquals($p, $el)) {
                $b = $null
                if ($p -is [System.Windows.Controls.Border] -or $p -is [System.Windows.Controls.Panel]) { $b = $p.Background }
                if ($null -ne $b) {
                    if ($b -isnot [System.Windows.Media.SolidColorBrush]) { return $null }
                    $a = ([double]$b.Color.A / 255.0) * [double]$b.Opacity
                    if ($a -gt 0.004) { [void]$layers.Add(@($b.Color, $a)); if ($a -ge 0.996) { $solid = $true; break } }
                }
            }
            $p = [System.Windows.Media.VisualTreeHelper]::GetParent($p)
        }
        if (-not $solid) { return $null }
        $c = $layers[$layers.Count - 1][0]
        for ($i = $layers.Count - 2; $i -ge 0; $i--) { $c = & $mix $layers[$i][0] ([double]$layers[$i][1]) $c }
        [pscustomobject]@{ Color = $c; Opacity = $opacity }
    }
    # The contrast of a text brush on what is behind its element: an object with Ratio, Fore and Back ('#RRGGBB'), or $null when it
    # cannot be measured (no solid brush, or no solid background).
    $ratioOf = {
        param($el, $brush)
        if ($brush -isnot [System.Windows.Media.SolidColorBrush]) { return $null }
        $bg = & $behind $el
        if ($null -eq $bg) { return $null }
        $a = ([double]$brush.Color.A / 255.0) * [double]$brush.Opacity * [double]$bg.Opacity
        $fg = & $mix $brush.Color ([math]::Min(1.0, $a)) $bg.Color
        [pscustomobject]@{ Ratio = [double](Get-MspkiGuiContrastRatio -Foreground (& $hex $fg) -Background (& $hex $bg.Color)); Fore = (& $hex $fg); Back = (& $hex $bg.Color) }
    }
    # The nearest named elements above an element ("where is it").
    $whereIs = {
        param($el)
        $at = New-Object System.Collections.ArrayList; $q = $el
        while ($null -ne $q -and $at.Count -lt 3) { if ($q -is [System.Windows.FrameworkElement] -and [string]$q.Name) { [void]$at.Add([string]$q.Name) }; $q = [System.Windows.Media.VisualTreeHelper]::GetParent($q) }
        ($at -join '<')
    }
}.ToString()
