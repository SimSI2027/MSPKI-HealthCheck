# GUI-9 item 2 (CHECK-3B C3B-04, rubric lines A3, A9, A10, C4): in "CAs and templates" > Hierarchy the name of a CA always wins
# over the rights badge. Since GUI-8 the status badge held the whole right ("Healthy · 6 notes · needs local Administrators on
# <host>"): it took the room of the CA column, the names were cut to a few letters, columns were pushed out of the list, and under
# "Place in the hierarchy" the names were gone. Now: the badge says the state only; the exact right and host (still said in full)
# stand on a line of their own under the row's cells, as wide as the list and wrapping, so they are never cut; the row's
# accessible name holds the whole sentence. Pure part: the view model. Window part: the real window (off-screen) at the minimum size,
# at the sizes a 1920 x 1080 screen has at 150 % (also maximised with the taskbar) and 125 %, and at 1920 x 1080.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1') { . (Join-Path $script:GuiFolder $f) }
    $runFile = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'out\estate') -Change $script:Gui9NeedsRights
    $script:Estate = Read-MspkiGuiResults -Path $runFile
    $script:View = Get-MspkiGuiPkiHierarchyView -Inventory $script:Estate.Inventory -Findings @($script:Estate.Findings) -RunInfo $script:Estate.RunInfo
    $script:Sep = $script:MspkiGuiPkiSep
    # The rows of Enterprise CAs whose own state is healthy: their badge is where the right stood.
    $script:RightsRows = @($script:View.Rows | Where-Object { $_.Enterprise -and [string]$_.StatusPill.Text -match 'needs local Administrators on ' })

    $body = {
        $r = [ordered]@{}
        $inf = New-Object System.Windows.Size([double]::PositiveInfinity, [double]::PositiveInfinity)
        $touched = New-Object System.Collections.ArrayList
        # Is a one-line text cut (it would be wider than the room it got)?
        $isCut = { param($tb) $tb.Measure($inf); [void]$touched.Add($tb); (($tb.DesiredSize.Width - $tb.Margin.Left - $tb.Margin.Right) -gt $tb.ActualWidth + 0.6) }
        $texts = {
            param($root)
            $found = New-Object System.Collections.ArrayList
            $walk = New-Object System.Collections.Stack; $walk.Push($root)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                if ($el -is [System.Windows.Controls.TextBlock] -and [string]$el.Text) { [void]$found.Add($el) }
                if ($el -is [System.Windows.Media.Visual]) { $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el); for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) } }
            }
            return $found.ToArray()
        }
        $tipOf = {
            param($el)
            $d = $el; $n = 0
            while ($null -ne $d -and $n -lt 6) {
                if ($d -is [System.Windows.FrameworkElement] -and $null -ne $d.ToolTip) { return [string]$d.ToolTip }
                $d = [System.Windows.Media.VisualTreeHelper]::GetParent($d); $n++
            }
            return ''
        }
        Select-MspkiGuiTab -Index 9; & $settle
        Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
        $minSize = Get-MspkiGuiSnapshotMinimumSize -Window $win
        $sizes = [ordered]@{ min = @($minSize.Width, $minSize.Height); w150 = @(1280, 672); s150 = @(1280, 720); s125 = @(1536, 864); fhd = @(1920, 1080) }
        $bad = New-Object System.Collections.ArrayList
        $facts = New-Object System.Collections.ArrayList
        foreach ($sz in $sizes.Keys) {
            Set-MspkiGuiSnapshotLayout -Window $win -Width $sizes[$sz][0] -Height $sizes[$sz][1]
            & $settle
            $ui.PkiHierList.SelectedIndex = -1; & $settle
            $rows = @($ui.PkiHierList.ItemsSource)
            $listRight = $ui.PkiHierList.ActualWidth
            $nameCut = 0; $rightsRows = 0; $seenRows = 0; $subCut = 0; $wrapped = 0; $minName = 1e9
            for ($i = 0; $i -lt $rows.Count; $i++) {
                $row = $rows[$i]
                $c = $ui.PkiHierList.ItemContainerGenerator.ContainerFromItem($row)
                if ($null -eq $c) { $ui.PkiHierList.ScrollIntoView($row); & $settle; $c = $ui.PkiHierList.ItemContainerGenerator.ContainerFromItem($row) }
                if ($null -eq $c) { [void]$bad.Add(('{0}: no row for {1}' -f $sz, $row.Label)); continue }
                $seenRows++
                $all = @(& $texts $c)
                # The name: whole.
                $name = @($all | Where-Object { [string]$_.Text -eq [string]$row.Label -and $_.FontWeight.ToOpenTypeWeight() -ge 600 })[0]
                if ($null -eq $name) { [void]$bad.Add(('{0}: the name of {1} is not on show' -f $sz, $row.Label)); continue }
                if ($name.ActualWidth -lt $minName) { $minName = $name.ActualWidth }
                if (& $isCut $name) { $nameCut++; [void]$bad.Add(('{0}: the name "{1}" is cut ({2:N0} px)' -f $sz, $row.Label, $name.ActualWidth)) }
                # The badge: the state only, whole.
                $pillText = [string]$row.ShownPill.Text
                if ($pillText -match 'needs ') { [void]$bad.Add(('{0}: the badge of {1} still holds the right: {2}' -f $sz, $row.Label, $pillText)) }
                $pill = @($all | Where-Object { [string]$_.Text -eq $pillText })[0]
                if ($pillText -and $null -eq $pill) { [void]$bad.Add(('{0}: the badge of {1} is not on show' -f $sz, $row.Label)) }
                elseif ($null -ne $pill -and (& $isCut $pill)) { [void]$bad.Add(('{0}: the badge "{1}" of {2} is cut' -f $sz, $pillText, $row.Label)) }
                # No column is pushed out of the list: the templates cell is on show and every text of the row ends inside the list.
                $tpl = @($all | Where-Object { [string]$_.Text -eq [string]$row.TemplatesText -and [string]$_.ToolTip -eq [string]$row.TemplatesTip })[0]
                if ($null -eq $tpl) { [void]$bad.Add(('{0}: the templates cell of {1} is not on show' -f $sz, $row.Label)) }
                foreach ($cell in $all) {
                    $right = $cell.TransformToAncestor($ui.PkiHierList).Transform((New-Object System.Windows.Point($cell.ActualWidth, 0))).X
                    if ($right -gt $listRight + 0.5) { [void]$bad.Add(('{0}: "{1}" in the row of {2} ends at {3:N0}, outside the list ({4:N0})' -f $sz, $cell.Text, $row.Label, $right, $listRight)) }
                }
                # The right: under the name, in full; when it is cut it has an ellipsis and its tooltip holds all of it.
                $need = [string]$row.RightsText
                if ($need) {
                    $rightsRows++
                    $sub = @($all | Where-Object { ([string]$_.Text).Contains($need) })[0]
                    if ($null -eq $sub) { [void]$bad.Add(('{0}: the right of {1} is not on show ("{2}")' -f $sz, $row.Label, $need)); continue }
                    # It is whole: text that wraps (never trimmed), inside the list, under the name's line and starting where the name starts.
                    if ($sub.TextWrapping -eq [System.Windows.TextWrapping]::NoWrap -or $sub.TextTrimming -ne [System.Windows.TextTrimming]::None) { $subCut++; [void]$bad.Add(('{0}: the right of {1} does not wrap (it could be cut)' -f $sz, $row.Label)) }
                    $at = $sub.TransformToAncestor($ui.PkiHierList).Transform((New-Object System.Windows.Point(0, 0)))
                    if ($at.X + $sub.ActualWidth -gt $listRight + 0.5) { [void]$bad.Add(('{0}: the right of {1} ends at {2:N0}, outside the list ({3:N0})' -f $sz, $row.Label, ($at.X + $sub.ActualWidth), $listRight)) }
                    $nameAt = $name.TransformToAncestor($ui.PkiHierList).Transform((New-Object System.Windows.Point(0, 0)))
                    if ($at.Y -lt $nameAt.Y + $name.ActualHeight) { [void]$bad.Add(('{0}: the right of {1} is not under its name' -f $sz, $row.Label)) }
                    if ($at.X -lt $nameAt.X - 0.5 -or $at.X -gt $nameAt.X + 24) { [void]$bad.Add(('{0}: the right of {1} starts at {2:N0}, the name at {3:N0}' -f $sz, $row.Label, $at.X, $nameAt.X)) }
                    if ($sub.ActualHeight -gt 20) { $wrapped++ }
                    $say = [string][System.Windows.Automation.AutomationProperties]::GetName($c)
                    if (-not $say.ToLowerInvariant().Contains($need.ToLowerInvariant())) { [void]$bad.Add(('{0}: the accessible name of {1} does not hold the right: {2}' -f $sz, $row.Label, $say)) }
                }
            }
            # The details pane of a CA that signed others: the names under "Place in the hierarchy" are whole.
            $parent = @($rows | Where-Object { $k = [string]$_.Key; @($rows | Where-Object { [string]$_.Node.ParentKey -eq $k -and [string]$_.StatusPill.Text -match 'needs ' }).Count -gt 0 })[0]
            $paneNames = 0
            if ($null -ne $parent) {
                $ui.PkiHierList.SelectedItem = $parent; & $settle
                $kids = @($rows | Where-Object { [string]$_.Node.ParentKey -eq [string]$parent.Key })
                $paneTexts = @(& $texts $ui.PkiHost)
                foreach ($kid in $kids) {
                    $t = @($paneTexts | Where-Object { [string]$_.Text -eq [string]$kid.Label })[0]
                    if ($null -eq $t) { [void]$bad.Add(('{0}: the pane does not show the name {1}' -f $sz, $kid.Label)); continue }
                    $paneNames++
                    if (& $isCut $t) { [void]$bad.Add(('{0}: in the pane the name "{1}" is cut ({2:N0} px)' -f $sz, $kid.Label, $t.ActualWidth)) }
                }
                foreach ($t in @($paneTexts | Where-Object { [string]$_.Text -match '^(Healthy|No findings).*needs ' })) { [void]$bad.Add(('{0}: a badge in the pane still holds the right: {1}' -f $sz, $t.Text)) }
                # The right of each linked CA is in the link's second line, whole (not trimmed by the two-line limit).
                foreach ($kid in @($kids | Where-Object { [string]$_.RightsText })) {
                    $t = @($paneTexts | Where-Object { (Remove-MspkiGuiBreakHint -Text ([string]$_.Text)).EndsWith([string]$kid.RightsText) -and ([string]$_.Text).StartsWith('Signed by') })[0]
                    if ($null -eq $t) { [void]$bad.Add(('{0}: the pane link of {1} does not say the right' -f $sz, $kid.Label)); continue }
                    $t.Measure((New-Object System.Windows.Size($t.ActualWidth, [double]::PositiveInfinity))); [void]$touched.Add($t)
                    if ($t.DesiredSize.Height -gt $t.ActualHeight + 0.6) { [void]$bad.Add(('{0}: the right in the pane link of {1} is cut ({2:N0} of {3:N0} px high)' -f $sz, $kid.Label, $t.ActualHeight, $t.DesiredSize.Height)) }
                }
            }
            # The details pane of a CA that needs the right: the right is said there in full, in text that wraps.
            $own = @($rows | Where-Object { [string]$_.StatusPill.Text -match 'needs ' })[0]
            $paneRight = $false
            if ($null -ne $own) {
                $ui.PkiHierList.SelectedItem = $own; & $settle
                $ownRight = ([string]$own.StatusPill.Text).Substring(([string]$own.StatusPill.Text).IndexOf('needs '))
                foreach ($t in @(& $texts $ui.PkiHost)) {
                    # (The pane puts invisible break hints into long values; they are taken out before the comparison.)
                    $plain = Remove-MspkiGuiBreakHint -Text ([string]$t.Text)
                    if ($plain.Contains($ownRight) -and $t.TextWrapping -ne [System.Windows.TextWrapping]::NoWrap) { $paneRight = $true }
                }
                if (-not $paneRight) { [void]$bad.Add(('{0}: the pane of {1} does not say the right in wrapping text' -f $sz, $own.Label)) }
            }
            foreach ($t in $touched) { $t.InvalidateMeasure() }; $touched.Clear(); $win.UpdateLayout()
            [void]$facts.Add(('{0}: rows {1}, with a right {2}, names cut {3}, narrowest name {4:N0} px, rights that could be cut {5}, rights on two lines {7}, names in the pane {6}' -f $sz, $seenRows, $rightsRows, $nameCut, $minName, $subCut, $paneNames, $wrapped))
        }
        # A very long CA name: cut with an ellipsis (its tooltip holds it), but never to a few letters; where the window is wider
        # the name gets the room (before GUI-9 the badge took it at every size).
        $rows = @($ui.PkiHierList.ItemsSource)
        $long = 'Example Corporate Issuing Certification Authority 2031 G2'
        $victim = @($rows | Where-Object { [string]$_.StatusPill.Text -match 'needs ' } | Sort-Object -Property Depth -Descending)[0]
        $victim.Label = $long; $victim.Name = $long
        $ui.PkiHierList.ItemsSource = $null; $ui.PkiHierList.ItemsSource = $rows
        $cv = [System.Windows.Data.CollectionViewSource]::GetDefaultView($ui.PkiHierList.ItemsSource)
        if ($null -ne $cv) { $cv.GroupDescriptions.Clear(); [void]$cv.GroupDescriptions.Add((New-Object System.Windows.Data.PropertyGroupDescription('Group'))) }
        $r.LongLetters = [ordered]@{}; $r.LongWidth = [ordered]@{}
        foreach ($sz in 'min', 's125') {
            Set-MspkiGuiSnapshotLayout -Window $win -Width $sizes[$sz][0] -Height $sizes[$sz][1]; & $settle
            $c = $ui.PkiHierList.ItemContainerGenerator.ContainerFromItem($victim)
            if ($null -eq $c) { $ui.PkiHierList.ScrollIntoView($victim); & $settle; $c = $ui.PkiHierList.ItemContainerGenerator.ContainerFromItem($victim) }
            $t = @(& $texts $c | Where-Object { [string]$_.Text -eq $long })[0]
            $r.LongShown = ($null -ne $t)
            if ($null -eq $t) { break }
            $r.LongWidth[$sz] = [double]$t.ActualWidth
            if ($sz -eq 'min') {
                $r.LongCut = [bool](& $isCut $t); $t.InvalidateMeasure(); $win.UpdateLayout()
                $r.LongEllipsis = ($t.TextTrimming -ne [System.Windows.TextTrimming]::None)
                $r.LongTip = (& $tipOf $t)
            }
            # How many letters are on show: the widest start of the name that fits the room the text got.
            $shown = 0
            for ($n = 1; $n -le $long.Length; $n++) {
                $ft = New-Object System.Windows.Media.FormattedText($long.Substring(0, $n), [System.Globalization.CultureInfo]::InvariantCulture, [System.Windows.FlowDirection]::LeftToRight, (New-Object System.Windows.Media.Typeface($t.FontFamily, $t.FontStyle, $t.FontWeight, $t.FontStretch)), $t.FontSize, [System.Windows.Media.Brushes]::Black, 1.0)
                if ($ft.Width -le $t.ActualWidth) { $shown = $n } else { break }
            }
            $r.LongLetters[$sz] = $shown
        }
        $r.Bad = @($bad); $r.Facts = @($facts)
        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]$r
    }.ToString()
    $script:W = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Gui9.Hierarchy' -Value $script:W
}

Describe 'GUI-9 item 2 (C3B-04): the view model of the Hierarchy list' {
    It 'the estate of the test has CAs whose settings need a right, with long host names' {
        $script:RightsRows.Count | Should -BeGreaterThan 2
    }
    It 'the badge of the list says the state only; the full state with the right stays for the accessible sentence' {
        foreach ($row in $script:RightsRows) {
            $row.ShownPill.Text | Should -Not -Match 'needs ' -Because $row.Name
            $row.ShownPill.Text | Should -Match '^(Healthy|No findings)' -Because $row.Name
            $row.StatusPill.Text | Should -Match 'needs local Administrators on ' -Because $row.Name
            $row.StatusPill.Text.StartsWith([string]$row.ShownPill.Text) | Should -BeTrue -Because $row.Name
        }
    }
    It 'the right and the host stand on a line of their own under the row, word for word as the badge said them' {
        foreach ($row in $script:RightsRows) {
            $row.RightsText | Should -Match '^needs local Administrators on \S+$' -Because $row.Name
            $row.StatusPill.Text.EndsWith([string]$row.RightsText) | Should -BeTrue -Because $row.Name
            $row.HasRights | Should -BeTrue
            $row.RightsLine | Should -Be ('CA-side settings not read: ' + [string]$row.RightsText)
            # The line under the name stays the type.
            $row.Sub | Should -Be ([string]$row.KindText)
        }
    }
    It 'a CA that needs no right has no such line and keeps its badge' {
        $plain = @($script:View.Rows | Where-Object { $_ -notin $script:RightsRows })
        $plain.Count | Should -BeGreaterThan 0
        foreach ($row in $plain) { $row.HasRights | Should -BeFalse; [string]$row.RightsLine | Should -Be ''; [string]$row.RightsText | Should -Be ''; $row.ShownPill.Text | Should -Not -BeNullOrEmpty }
    }
    It 'the "At a glance" cards count the extra lines before they take room under the rows' {
        (Test-MspkiGuiPkiGlanceFit -PanelHeight 700 -Rows 5 -Groups 2) | Should -BeTrue
        (Test-MspkiGuiPkiGlanceFit -PanelHeight 700 -Rows 5 -Groups 2 -RightsRows 4) | Should -BeFalse
    }
    It 'the sentence a screen reader reads still holds the right and the host' {
        foreach ($row in $script:RightsRows) { $row.Say.ToLowerInvariant().Contains(([string]$row.RightsText).ToLowerInvariant()) | Should -BeTrue -Because $row.Say }
    }
    It 'the details pane shows the short badge and says the right as a fact of the CA' {
        $row = $script:RightsRows[0]
        $pane = Get-MspkiGuiPkiCaPane -Row $row -View $script:View -Matrix $script:Estate.Inventory.TemplateMatrix -Inventory $script:Estate.Inventory
        $pane.Pills[0].Text | Should -Be ([string]$row.ShownPill.Text)
        $facts = @($pane.Sections | Where-Object { $_.Title -eq 'This CA' })[0].Facts
        $fact = @($facts | Where-Object { $_.Name -eq 'CA-side settings' })[0]
        $fact | Should -Not -BeNullOrEmpty
        $fact.Value | Should -Be ('Not read: ' + [string]$row.RightsText)
    }
    It 'under "Place in the hierarchy" a CA is named with the short badge, and the right stands in its second line' {
        $kid = @($script:RightsRows | Where-Object { [string]$_.Node.ParentKey })[0]
        $parent = @($script:View.Rows | Where-Object { $_.Key -eq [string]$kid.Node.ParentKey })[0]
        $pane = Get-MspkiGuiPkiCaPane -Row $parent -View $script:View -Matrix $script:Estate.Inventory.TemplateMatrix -Inventory $script:Estate.Inventory
        $links = @(@($pane.Sections | Where-Object { $_.Title -eq 'Place in the hierarchy' })[0].Links)
        $link = @($links | Where-Object { $_.Tag -eq $kid.Tag })[0]
        $link.Name | Should -Be ([string]$kid.Label)
        # The state alone: the name beside it wins the room (the number of notes is on the CA's own row and pane).
        $link.Pill.Text | Should -Be (([string]$kid.ShownPill.Text) -split [regex]::Escape($script:Sep))[0]
        $link.Pill.Tone | Should -Be ([string]$kid.ShownPill.Tone)
        $link.Pill.Text | Should -Not -Match 'needs |notes'
        (Remove-MspkiGuiBreakHint -Text $link.Sub) | Should -Match ([regex]::Escape([string]$kid.RightsText) + '$')
        # The link that carries a right shows its second line in full.
        $link.Tall | Should -BeTrue
    }
}

Describe 'GUI-9 item 2 (C3B-04): the Hierarchy list in the window, at five sizes' {
    It 'measured every row at every size' {
        @($script:W.Facts).Count | Should -Be 5 -Because (@($script:W.Facts) -join '; ')
        foreach ($f in @($script:W.Facts)) { $f | Should -Match 'with a right [3-9]' }
    }
    It 'every name is whole, every badge is whole and says the state only, no column is pushed out, and the right is under the name' {
        (@($script:W.Bad) -join "`n") | Should -Be '' -Because (@($script:W.Facts) -join '; ')
    }
    It 'a very long name is cut with an ellipsis and a tooltip, shows 13 letters or more at the minimum size and gets the room of a wider window' {
        $script:W.LongShown | Should -BeTrue
        $script:W.LongCut | Should -BeTrue
        $script:W.LongEllipsis | Should -BeTrue
        $script:W.LongTip | Should -Be 'Example Corporate Issuing Certification Authority 2031 G2'
        [int]$script:W.LongLetters['min'] | Should -BeGreaterThan 12 -Because ('{0:N0} px' -f $script:W.LongWidth['min'])
        # 1536 x 864 (a 1920 x 1080 screen at 125 %): before GUI-9 the badge left the name its minimum here too (14 letters).
        [int]$script:W.LongLetters['s125'] | Should -BeGreaterThan 22 -Because ('{0:N0} px' -f $script:W.LongWidth['s125'])
    }
}
