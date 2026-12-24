# GUI-8 Priority 3 (rubric lines A4, A9, A10 of docs\GUI-DESIGN.md section 6): two audits of the WHOLE window, the real window
# off-screen, on every page (and every view of "CAs and templates", with a finding's details open), with the command palette and
# three sheets open, in the light, the dark and the high-contrast palette.
#   A4  every piece of text an enabled element shows has a contrast of 4.5:1 or more against what is behind it (3:1 for large text and
#       for icons), measured from the brushes the window really uses (opacity and see-through backgrounds blended in);
#   A9 / A10  no text anywhere is a type name or a format placeholder ("System.String[]", "@{...}", "{0}"): the defect VERIFY-2
#       found on the map (V2-02), now looked for on every page, not only where it was found.
# Limits, said plainly: a background drawn by a sibling (not an ancestor) of the text is not seen; rows a table has not created
# (virtualised) are not measured; gradients are skipped and counted.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'

    function Invoke-InStaRunspace {
        param([string]$Script, [object[]]$Arguments = @())
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = [System.Threading.ApartmentState]::STA
        $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
        $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create()
        $ps.Runspace = $rs
        [void]$ps.AddScript($Script)
        foreach ($a in $Arguments) { [void]$ps.AddArgument($a) }
        try {
            $out = @((Invoke-TestStaWindow -PowerShell $ps))
            if ($ps.Streams.Error.Count -gt 0) { throw ($ps.Streams.Error | ForEach-Object { $_.ToString() }) -join '; ' }
            return $out
        }
        finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    }

    Import-Module $script:ModulePath -Force
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    . (Join-Path $PSScriptRoot 'Gui8.QuantumEstate.ps1')
    # An estate with something on every page: the example.test fixture, the estate sample (hierarchies, matrix, issued rows) and the
    # Quantum Readiness model of the small post-quantum estate.
    $estateFolder = Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($estateFolder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $estateFolder -IssuedRows 40
    $pq = & $script:Estate -StandardUser
    $doc.Inventory | Add-Member -NotePropertyName QuantumReadiness -NotePropertyValue (& $script:Analyze $pq).Model -Force
    $doc.Inventory.CACertificates = @(@($doc.Inventory.CACertificates) + @($pq.Discovery.Inventory.CACertificates | ForEach-Object { $_ | Select-Object -Property * -ExcludeProperty Certificate }))
    $runFile = Join-Path $estateFolder 'results.json'
    [System.IO.File]::WriteAllText($runFile, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))

    $script:R = Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script {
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
        & $settle
        $top = $win.Content

        $low = New-Object System.Collections.ArrayList      # text under its contrast floor
        $raw = New-Object System.Collections.ArrayList      # text that is a type name or a placeholder
        $count = @{ Text = 0; Skipped = 0; Places = 0 }; $places = New-Object System.Collections.ArrayList
        $seen = New-Object 'System.Collections.Generic.HashSet[string]'
        $hex = { param($c) '#{0:X2}{1:X2}{2:X2}' -f $c.R, $c.G, $c.B }
        $mix = { param($over, [double]$a, $under) [System.Windows.Media.Color]::FromRgb([byte][math]::Round($over.R * $a + $under.R * (1 - $a)), [byte][math]::Round($over.G * $a + $under.G * (1 - $a)), [byte][math]::Round($over.B * $a + $under.B * (1 - $a))) }
        # What is behind an element: the nearest ancestors' solid backgrounds, see-through ones blended onto what is under them. Also
        # returns the opacity the element is drawn with. $null when a gradient or a picture is in the way.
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
                    # Only what is drawn: a Border or a Panel. (A control's own Background is drawn by a Border of its template, when
                    # the template uses it at all.)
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
            # The opacity of the ancestors between the element and the background is close enough to the element's own for this audit.
            [pscustomobject]@{ Color = $c; Opacity = $opacity }
        }
        $check = {
            param([string]$where, $tb, [string]$text, $brush, [bool]$glyph)
            if (-not $text.Trim()) { return }
            if ($text -match 'System\.[A-Z]\w*(\.\w+)*(\[\])?|^@\{|\{\d\}|PSCustomObject|Hashtable') { $k = 'raw|' + $where + '|' + $text; if ($seen.Add($k)) { [void]$raw.Add(('{0}: {1}' -f $where, $text)) } }
            if (-not $tb.IsEnabled) { return }
            if ($brush -isnot [System.Windows.Media.SolidColorBrush]) { $count.Skipped++; return }
            $bg = & $behind $tb
            if ($null -eq $bg) { $count.Skipped++; return }
            $count.Text++
            $a = ([double]$brush.Color.A / 255.0) * [double]$brush.Opacity * [double]$bg.Opacity
            $fg = & $mix $brush.Color ([math]::Min(1.0, $a)) $bg.Color
            $ratio = [double](Get-MspkiGuiContrastRatio -Foreground (& $hex $fg) -Background (& $hex $bg.Color))
            $large = $glyph -or ($tb.FontSize -ge 24) -or ($tb.FontSize -ge 18.5 -and $tb.FontWeight.ToOpenTypeWeight() -ge 600)
            $floor = $(if ($glyph -or $large) { 3.0 } else { 4.5 })
            if ($ratio -lt $floor) {
                $show = $text.Trim(); if ($show.Length -gt 36) { $show = $show.Substring(0, 36) }
                if ($glyph) { $show = 'icon U+{0:X4}' -f [int][char]$show[0] }
                $k = '{0}|{1}|{2}|{3}' -f $where, $show, (& $hex $fg), (& $hex $bg.Color)
                # Where it is: the nearest named elements above it.
                $at = New-Object System.Collections.ArrayList; $q = $tb
                while ($null -ne $q -and $at.Count -lt 3) { if ($q -is [System.Windows.FrameworkElement] -and [string]$q.Name) { [void]$at.Add([string]$q.Name) }; $q = [System.Windows.Media.VisualTreeHelper]::GetParent($q) }
                if ($seen.Add($k)) { [void]$low.Add(('{0}: "{1}" {2} on {3} = {4:0.00} (needs {5:0.0}) in {6}' -f $where, $show, (& $hex $fg), (& $hex $bg.Color), $ratio, $floor, ($at -join '<'))) }
            }
        }
        # FIX-3C (C3C-06): the palette every place must be measured in, and the places that were shown in another one. The walk below is
        # one piece of work for the window's thread, so a palette that is right before and after it was right for the whole place.
        $held = @{ Palette = $null; Back = ''; Text = '' }
        $drift = New-Object System.Collections.ArrayList
        $perSet = [ordered]@{}; $sets = $null
        $hold = {
            param([string]$name)
            # A contrast theme is known by its own colours, not by what the window happens to show now.
            $want = $null; if ($null -ne $sets -and $sets.Contains($name)) { $want = $sets[$name] }
            $held.Palette = $win.Resources.MergedDictionaries[0]
            $held.Back = & $hex $held.Palette['B.Window'].Color; $held.Text = & $hex $held.Palette['B.Text'].Color
            if ($null -ne $want) { $held.Back = [string]$want.Window; $held.Text = [string]$want.WindowText }
            $perSet[$name] = [pscustomobject]@{ Name = $name; Back = $held.Back; Text = $held.Text; Places = 0; Held = 0; Texts = 0; Low = 0 }
        }
        $isHeld = {
            [object]::ReferenceEquals($win.Resources.MergedDictionaries[0], $held.Palette) -and
                (& $hex $win.FindResource('B.Window').Color) -eq $held.Back -and (& $hex $win.FindResource('B.Text').Color) -eq $held.Text
        }
        $audit = {
            param([string]$where)
            $count.Places++; [void]$places.Add($where)
            $of = $perSet[@($perSet.Keys)[-1]]; $of.Places++
            $before = & $isHeld; $textBefore = [int]$count.Text; $lowBefore = $low.Count
            $walk = New-Object System.Collections.Stack
            $walk.Push($top)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and (-not $el.IsVisible -or $el.Opacity -le 0.01)) { continue }
                if ($el -is [System.Windows.Controls.TextBlock] -and $el.ActualWidth -gt 0 -and $el.ActualHeight -gt 0) {
                    $glyph = ([string]$el.FontFamily -match 'Segoe (Fluent Icons|MDL2 Assets)')
                    $runs = @($el.Inlines | Where-Object { $_ -is [System.Windows.Documents.Run] })
                    if ($runs.Count -gt 0 -and $el.Inlines.Count -gt 1) { foreach ($run in $runs) { & $check $where $el ([string]$run.Text) $run.Foreground $glyph } }
                    else { & $check $where $el ([string]$el.Text) $el.Foreground $glyph }
                }
                # REL-2D: an icon that is drawn only (theme styles Icon and ToneIcon, the icons of the map) is measured as an icon text is.
                if ($el -is [System.Windows.Documents.Glyphs] -and $el.ActualWidth -gt 0 -and $el.ActualHeight -gt 0) { & $check $where $el ([string]$el.UnicodeString) $el.Fill $true }
                if ($el -is [System.Windows.Media.Visual] -or $el -is [System.Windows.Media.Media3D.Visual3D]) {
                    $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                    for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
                }
            }
            if ($before -and (& $isHeld)) { $of.Held++ } else { [void]$drift.Add($where) }
            $of.Texts += ([int]$count.Text - $textBefore); $of.Low += ($low.Count - $lowBefore)
        }
        $everywhere = {
            param([string]$palette)
            & $hold $palette
            foreach ($i in 0..10) {
                Select-MspkiGuiTab -Index $i; & $settle
                if ($i -eq 1 -and $ui.FindingsGrid.Items.Count -gt 0) { $ui.FindingsGrid.SelectedIndex = 0; & $settle }
                & $audit ('{0} {1}' -f $palette, [string]$ui.Tabs.SelectedItem.Name)
            }
            # MIG-GUI: the planner, with a plan on show: the five steps of its page and the Migration view of the map.
            foreach ($pl in Get-MspkiGuiSnapshotMigrationPlace) { if (Show-MspkiGuiSnapshotMigrationPlace -Place $pl) { & $settle; & $audit ('{0} {1}' -f $palette, $pl) } }
            [void](Show-MspkiGuiSnapshotMigrationPlace -Place 'Reset')
            Select-MspkiGuiTab -Index 9; & $settle
            foreach ($mode in 'Templates', 'Addresses', 'Issued', 'Watch', 'Local') { Set-MspkiGuiPkiView -Mode $mode; & $settle; & $audit ('{0} TabPki-{1}' -f $palette, $mode) }
            Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
            # What opens over a page: the command palette and three sheets (rights, thresholds, a CA certificate).
            Select-MspkiGuiTab -Index 0; & $settle
            Open-MspkiGuiPalette; & $settle; & $audit ('{0} palette' -f $palette); Close-MspkiGuiPalette -NoReturn; & $settle
            if (Open-MspkiGuiRightsSheet) { & $settle; & $audit ('{0} sheet-rights' -f $palette); [void](Close-MspkiGuiSheet); & $settle }
            [void](Open-MspkiGuiThresholdSheet); & $settle
            if ($ui.SheetLayer.Visibility -eq 'Visible') { & $audit ('{0} sheet-thresholds' -f $palette); [void](Close-MspkiGuiSheet); & $settle }
            # The first CA certificate of the results that has a sheet.
            foreach ($tp in @($g.Data.Inventory.CACertificates | ForEach-Object { [string]$_.Thumbprint } | Where-Object { $_ })) {
                if (Open-MspkiGuiCaCertSheet -Thumbprint $tp) { & $settle; & $audit ('{0} sheet-certificate' -f $palette); [void](Close-MspkiGuiSheet); & $settle; break }
            }
        }
        # FIX-3C (C3C-06): the window follows Windows every two seconds, and Windows here is in no contrast theme: the watch would put the
        # dark colours back in the middle of the audit. It is stopped, so a palette stays until the audit changes it.
        $g.ThemeTimer.Stop()
        # The palettes are changed the way the window changes them (the theme button; Windows high contrast): the palette is swapped
        # and what the code draws is drawn again. Nothing else is rebuilt, so a colour that was fixed when a page was built shows here.
        Set-MspkiGuiTheme -Mode Light -Force; & $settle
        & $everywhere 'Light'
        Set-MspkiGuiTheme -Mode Dark -Force; & $settle
        & $everywhere 'Dark'
        # The high-contrast palette is made of Windows' system colours. GUI-9: when Windows is in a contrast theme, the audit uses its
        # colours as they are. When it is not, the system colours of the desktop are no contrast theme at all (and they differ from
        # one desktop and session to the next: the default highlight blue on white is 4.499:1 or 4.53:1), so the audit shows the window
        # as each of the four contrast themes Windows ships would.
        $sets = [ordered]@{}
        if ([System.Windows.SystemParameters]::HighContrast) { $sets['High'] = $null }
        else { foreach ($ct in $script:MspkiGuiContrastThemes.Keys) { $sets['High-' + [string]$ct] = $script:MspkiGuiContrastThemes[$ct] } }
        foreach ($name in $sets.Keys) {
            if ($null -eq $sets[$name]) { Set-MspkiGuiPalette -Window $win -Theme HighContrast } else { Set-MspkiGuiPalette -Window $win -Theme HighContrast -Colors $sets[$name] }
            $g.ThemeEffective = 'HighContrast'
            if ($null -ne $g.Score) { Update-MspkiGuiScoreView -Score $g.Score; Update-MspkiGuiActionView -Actions $g.Actions; Invoke-MspkiGuiMapDraw -Force }
            if ($null -ne $g.MapPageDrawn) { Update-MspkiGuiMapPage }
            & $settle
            & $everywhere $name
        }
        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]@{ Low = $low.ToArray(); Raw = $raw.ToArray(); Text = [int]$count.Text; Skipped = [int]$count.Skipped; Places = [int]$count.Places; Names = ($places.ToArray() -join ', '); HighSets = [int]$sets.Count; Drift = $drift.ToArray(); PerSet = @($perSet.Values) }
    } | Select-Object -Last 1
    $to = [string]$env:MSPKI_GUI9_DUMP      # developer aid, never set by the suite (see Save-Gui9Dump in tests\Gui9.Shared.ps1)
    if ($to -and (Test-Path -LiteralPath $to)) { [System.IO.File]::WriteAllText((Join-Path $to 'Gui8.Rubric.json'), ($script:R | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false))) }
}

Describe 'GUI-8 Priority 3: the whole window, every page, three palettes' {
    It 'looked at every page and every view in each palette, and measured the text there' {
        # Eleven pages, five more views of "CAs and templates", the command palette, three sheets, and (MIG-GUI) the five steps of "Plan a
        # migration" with a plan on show and the Migration view of the map: 26 places in the light palette,
        # in the dark one and in each high-contrast colour set (Windows' own when it is in a contrast theme, else the four it ships).
        $script:R.HighSets | Should -BeIn @(1, 4)
        $script:R.Places | Should -Be (26 * (2 + $script:R.HighSets)) -Because $script:R.Names
        $script:R.Text | Should -BeGreaterThan 3000
        # Text whose background the audit cannot name (a gradient) stays a small part.
        $script:R.Skipped | Should -BeLessThan ($script:R.Text * 0.05)
    }
    It 'C3C-06: every place was measured in the palette it is listed under, all 104 contrast-theme places too' {
        (@($script:R.Drift) -join "`n") | Should -Be ''
        $sets = @($script:R.PerSet)
        $sets.Count | Should -Be (2 + $script:R.HighSets)
        foreach ($s in $sets) { $s.Held | Should -Be 26 -Because ('{0} ({1} on {2}) holds its colours in all its places' -f $s.Name, $s.Text, $s.Back) }
        # The contrast themes are different colour sets, and none of them is the dark palette.
        @($sets | ForEach-Object { $_.Back + $_.Text } | Sort-Object -Unique).Count | Should -Be $sets.Count
    }
    It 'A4: all text of enabled elements has 4.5:1 or more against its background (3:1 for large text and icons)' {
        ($script:R.Low -join "`n") | Should -Be ''
    }
    It 'A9, A10: no text is a type name or a format placeholder' {
        ($script:R.Raw -join "`n") | Should -Be ''
    }
}
