# GUI-9: what the window tests of this session share. Dot-source it in BeforeAll, after TestHelpers.ps1.
#   Invoke-Gui9Sta        runs a window script in its own STA runspace with the suite's time limit, and closes what it left.
#   New-Gui9EstateFile    a results.json with something on every page: the example.test fixture, the estate sample (hierarchies,
#                         matrix, issued rows) and the Quantum Readiness model of the small post-quantum estate (as Gui8.Rubric uses).
#   $script:Gui9Open      the start of every window script: loads the window code and opens the results off-screen.
#   $script:Gui9Measure   helpers a window script dot-sources: colour mixing, "what is behind this text", contrast.
#   $script:Gui9CutAudit  the cut-text audit of a window script: every text on show, cut without an ellipsis or without a tooltip.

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
        [scriptblock]$Change = $null,
        # FIX-3C: also a watch-list and certificates of this computer (without it the two lists of certificates are empty).
        [switch]$Certificates)
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    . (Join-Path $PSScriptRoot 'Gui8.QuantumEstate.ps1')
    [void][System.IO.Directory]::CreateDirectory($Folder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $Folder -IssuedRows $IssuedRows -Certificates:$Certificates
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

# The cut-text audit for a window script (after $script:Gui9Open and $script:Gui9Measure). & $cutAudit '<where>' looks at every
# text element on show and adds to:
#   $cutHard   "cut, no ellipsis": a text is wider or higher than the room it got, the element itself or an ancestor cuts it off
#              (WPF's layout clip), and no scroll bar reaches it in that direction;
#   $cutSoft   "ellipsis, no tooltip": a text that trims is cut, and neither it nor an element above it has a tooltip with all of it.
# 3. REL-2D (CHECK-3C C3C-07): a text squeezed to nothing. A text that shows its ellipsis and a tooltip is fine as long as something of
#    it can be read; one with less room than three letters (24 px, icons apart) is a fault, tooltip or not, also with no room at all.
# $cutCount counts the places, the texts and the trimmed texts. A finding is listed once per place and text (the first size and
# palette that showed it). With -Root only that part of the window is looked at.
# Limits, said plainly: text drawn by code on a canvas (the map, the chart of the Timeline) is not a text element and is not seen
# here (the map has its own tests); rows a list has not created (virtualised) are not measured; a cut by an element that lies
# over the text (not an ancestor) is not seen.
$script:Gui9CutAudit = {
    $cutTop = $win.Content
    $cutInf = [System.Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity)
    $cutHard = New-Object System.Collections.ArrayList
    $cutSoft = New-Object System.Collections.ArrayList
    $cutSeen = New-Object 'System.Collections.Generic.HashSet[string]'
    $cutCount = @{ Text = 0; Places = 0; Trimmed = 0 }; $cutPlaces = New-Object System.Collections.ArrayList
    $cutPlain = { param([string]$s) (Remove-MspkiGuiBreakHint -Text $s).Trim() }
    $cutShort = { param([string]$s) $s = $s.Trim() -replace '\s+', ' '; if ($s.Length -gt 70) { $s.Substring(0, 70) } else { $s } }
    $cutTipOf = {
        param($el)
        $d = $el; $n = 0
        while ($null -ne $d -and $n -lt 14) {
            if ($d -is [System.Windows.FrameworkElement] -and $null -ne $d.ToolTip) {
                $t = $d.ToolTip
                if ($t -is [System.Windows.Controls.ToolTip]) { $t = $t.Content }
                if ($t -is [System.Windows.Controls.TextBlock]) { return [string]$t.Text }
                return [string]$t
            }
            $d = [System.Windows.Media.VisualTreeHelper]::GetParent($d); $n++
        }
        return $null
    }
    $cutNameOf = {
        param($v)
        $n = $v.GetType().Name
        if ($v -is [System.Windows.FrameworkElement] -and [string]$v.Name) { $n = $n + ' ' + [string]$v.Name }
        $n
    }
    $cutAudit = {
        param([string]$where, $Root = $null)
        $cutCount.Places++; [void]$cutPlaces.Add($where)
        $win.UpdateLayout()
        # The place without its size and palette ("min Light TabMap" -> "TabMap"): one finding per place and text.
        $placeKey = ($where -replace '^(\S+ ){2}', '')
        $touched = New-Object System.Collections.ArrayList
        $walk = New-Object System.Collections.Stack
        $walk.Push($(if ($null -ne $Root) { $Root } else { $cutTop }))
        while ($walk.Count -gt 0) {
            $el = $walk.Pop()
            if ($el -is [System.Windows.UIElement] -and (-not $el.IsVisible -or $el.Opacity -le 0.01)) { continue }
            if ($el -is [System.Windows.Controls.TextBlock] -and ([string]$el.Text).Trim() -and [string]$el.FontFamily -notmatch 'Segoe (Fluent Icons|MDL2 Assets)' -and $el.ActualWidth -lt 24) {
                $has = [double]$el.ActualWidth; $el.Measure($cutInf); $needs = [double]$el.DesiredSize.Width - [double]$el.Margin.Left - [double]$el.Margin.Right
                [void]$touched.Add($el)
                if ($needs -gt $has + 0.6) {
                    $full = & $cutPlain ([string]$el.Text)
                    $k = 'none|' + $placeKey + '|' + $full
                    if ($cutSeen.Add($k)) { [void]$cutHard.Add(('{0} | {1} | squeezed to {2:N0} of {3:N0} px | in {4}' -f $where, (& $cutShort $full), $has, $needs, (& $whereIs $el))) }
                }
            }
            if ($el -is [System.Windows.Controls.TextBlock] -and $el.ActualWidth -gt 0 -and $el.ActualHeight -gt 0 -and ([string]$el.Text).Trim()) {
                $cutCount.Text++
                $w = [double]$el.ActualWidth; $h = [double]$el.ActualHeight
                $mw = [double]$el.Margin.Left + [double]$el.Margin.Right; $mh = [double]$el.Margin.Top + [double]$el.Margin.Bottom
                $icon = ([string]$el.FontFamily -match 'Segoe (Fluent Icons|MDL2 Assets)')
                $trims = ($el.TextTrimming -ne [System.Windows.TextTrimming]::None)
                $why = ''
                # 1. A text that trims: is it cut (then it shows an ellipsis)?
                if ($trims) {
                    $isCut = $false
                    if ($el.TextWrapping -eq [System.Windows.TextWrapping]::NoWrap) { $el.Measure($cutInf); $isCut = (($el.DesiredSize.Width - $mw) -gt $w + 0.6) }
                    else { $max = $el.MaxHeight; $el.MaxHeight = [double]::PositiveInfinity; $el.Measure([System.Windows.Size]::new(($w + $mw), [double]::PositiveInfinity)); $isCut = (($el.DesiredSize.Height - $mh) -gt $h + 0.6); $el.MaxHeight = $max }
                    [void]$touched.Add($el)
                    if ($isCut) {
                        $cutCount.Trimmed++
                        $full = & $cutPlain ([string]$el.Text)
                        $tip = & $cutTipOf $el
                        if ($null -eq $tip -or -not (& $cutPlain ([string]$tip)).Contains($full)) {
                            $k = 'soft|' + $placeKey + '|' + $full
                            if ($cutSeen.Add($k)) { [void]$cutSoft.Add(('{0} | {1} | in {2} | tooltip: {3}' -f $where, (& $cutShort $full), (& $whereIs $el), $(if ($null -eq $tip) { '(none)' } else { & $cutShort $tip }))) }
                        }
                    }
                }
                # 2. Any text: is a part of it cut off by itself or by an element above it (and not within reach of a scroll bar)?
                $rect = [System.Windows.Rect]::new(0, 0, $w, $h)
                $v = $el
                while ($null -ne $v -and -not $why) {
                    # The window's own content is laid out at the size under test, whatever the size of the real (off-screen)
                    # window is: its clip is the harness's, not the product's.
                    if ([object]::ReferenceEquals($v, $cutTop)) { break }
                    # The map is a world the user pans and zooms: what is outside the view is within reach (its own tests
                    # look at what the view shows first).
                    if ($v -is [System.Windows.FrameworkElement] -and [string]$v.Name -eq 'MapViewport') { break }
                    $clip = $null
                    if ($v -is [System.Windows.Media.Visual]) { $clip = [System.Windows.Media.VisualTreeHelper]::GetClip($v) }
                    if ($null -ne $clip) {
                        $cb = $clip.Bounds
                        $tr = $rect; $toV = $null
                        if (-not [object]::ReferenceEquals($v, $el)) {
                            try { $toV = $el.TransformToAncestor($v); $tr = $toV.TransformBounds($rect) } catch { break }
                        }
                        $scale = $(if ($rect.Width -gt 0) { $tr.Width / $rect.Width } else { 1.0 }); if ($scale -le 0) { $scale = 1.0 }
                        $cutSide = [math]::Max($tr.Right - $cb.Right, $cb.Left - $tr.Left) / $scale
                        $cutHigh = [math]::Max($tr.Bottom - $cb.Bottom, $cb.Top - $tr.Top) / $scale
                        $scrollH = $false; $scrollV = $false
                        if ($v -is [System.Windows.Controls.ScrollContentPresenter] -and $v.TemplatedParent -is [System.Windows.Controls.ScrollViewer]) {
                            $sv = $v.TemplatedParent
                            $scrollH = ([string]$sv.HorizontalScrollBarVisibility -ne 'Disabled'); $scrollV = ([string]$sv.VerticalScrollBarVisibility -ne 'Disabled')
                        }
                        if ($cutSide -gt 1.0 -and -not $scrollH) { $why = ('{0:N0} px of its width cut off by {1}' -f $cutSide, (& $cutNameOf $v)) }
                        elseif ($cutHigh -gt 2.0 -and -not $scrollV) { $why = ('{0:N0} px of its height cut off by {1}' -f $cutHigh, (& $cutNameOf $v)) }
                        elseif ($cutSide -gt 1.0 -or $cutHigh -gt 2.0) {
                            # Within reach of a scroll bar: go on with the part that is on show; nothing on show, nothing to judge.
                            $part = [System.Windows.Rect]::Intersect($tr, $cb)
                            if ($part.IsEmpty -or $part.Width -le 0 -or $part.Height -le 0) { break }
                            if ($null -ne $toV -and $null -ne $toV.Inverse) { $rect = $toV.Inverse.TransformBounds($part) } else { $rect = $part }
                        }
                    }
                    $v = [System.Windows.Media.VisualTreeHelper]::GetParent($v)
                }
                # (A text that trims and is narrower than its words is not "cut off by itself": it shows its ellipsis, rule 1.)
                if ($why -and -not ($trims -and $why -match 'by TextBlock')) {
                    $full = & $cutPlain ([string]$el.Text)
                    $shown = $(if ($icon) { 'icon U+{0:X4}' -f [int][char]$full[0] } else { & $cutShort $full })
                    $k = 'hard|' + $placeKey + '|' + $shown + '|' + ($why -replace '^\S+ px', '')
                    if ($cutSeen.Add($k)) { [void]$cutHard.Add(('{0} | {1} | {2} | in {3}' -f $where, $shown, $why, (& $whereIs $el))) }
                }
            }
            if ($el -is [System.Windows.Media.Visual] -or $el -is [System.Windows.Media.Media3D.Visual3D]) {
                $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
            }
        }
        foreach ($m in $touched) { $m.InvalidateMeasure() }
        $win.UpdateLayout()
    }
}.ToString()
