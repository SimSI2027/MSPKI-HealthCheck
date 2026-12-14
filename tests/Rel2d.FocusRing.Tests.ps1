# REL-2D (CHECK-3C C3C-11): the keyboard's focus ring on a selected row, as it is drawn. Two lists draw it over the row itself: the page
# list at the left (the page on show) and the rows of the Timeline. In a Windows contrast theme a selected row has the highlight colour,
# and the ring must stand out from it with 3:1 or more. The ring is drawn over the row in the window and its colour is measured against
# the row's own background. WPF draws a focus ring only after a real key stroke, which a test cannot send; so the ring's own template is
# put on the row with the other in-box adorner that takes a template (the one for a field in error): the same layer, the same row
# under it, the same colours. Runs off-screen (TESTING.md).
$ErrorActionPreference = 'Stop'

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    $runFile = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'run')
    $body = {
        try { $g.ThemeTimer.Stop() } catch { $null = $_ }
        $find = {
            param($root, [scriptblock]$test)
            $queue = New-Object System.Collections.Queue; $queue.Enqueue($root)
            while ($queue.Count -gt 0) {
                $el = $queue.Dequeue()
                if (& $test $el) { return $el }
                for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el); $i++) { $queue.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
            }
            return $null
        }
        $hexOf = { param($b) if ($b -is [System.Windows.Media.SolidColorBrush]) { '#{0:X2}{1:X2}{2:X2}' -f $b.Color.R, $b.Color.G, $b.Color.B } else { '' } }
        # The ring of $row, drawn over it: the template of the row's own focus visual in an adorner of that row.
        $slot = [System.Windows.Controls.Canvas]::LeftProperty
        $ring = {
            param($row, [bool]$flip)
            $rect = $null
            $out = [pscustomobject]@{ Flipped = ''; Drawn = $false; Selected = [bool]$row.IsSelected; Ring = ''; Back = ''; Ratio = 0.0 }
            $template = @($row.FocusVisualStyle.Setters | Where-Object { $_.Property -eq [System.Windows.Controls.Control]::TemplateProperty })[0].Value
            [System.Windows.Controls.Validation]::SetErrorTemplate($row, $template)
            $bind = New-Object System.Windows.Data.Binding('ActualWidth'); $bind.Source = $win
            $expr = [System.Windows.Data.BindingOperations]::SetBinding($row, $slot, $bind)
            [System.Windows.Controls.Validation]::MarkInvalid($expr, (New-Object System.Windows.Controls.ValidationError((New-Object System.Windows.Controls.ExceptionValidationRule), $expr)))
            & $settle; $win.UpdateLayout()
            foreach ($a in @([System.Windows.Documents.AdornerLayer]::GetAdornerLayer($row).GetAdorners($row))) {
                if ($null -eq $a -or -not [object]::ReferenceEquals($a.AdornedElement, $row)) { continue }
                $rect = & $find $a { param($e) $e -is [System.Windows.Shapes.Rectangle] }
                if ($null -eq $rect) { continue }
                # This adorner is as large as its content; the focus adorner is as large as the row. The ring is given the row's size.
                $rect.Width = $row.ActualWidth - 2 * $rect.Margin.Left; $rect.Height = $row.ActualHeight - 2 * $rect.Margin.Top; & $settle; $win.UpdateLayout()
                $out.Drawn = [bool]($rect.ActualWidth -gt 100 -and $rect.ActualHeight -gt 20 -and $rect.StrokeThickness -ge 2); $out.Ring = & $hexOf $rect.Stroke
            }
            # The row's selection changes while the ring is on show (Enter on a page in the list): the ring follows.
            if ($flip -and $null -ne $rect) {
                $row.SetCurrentValue([System.Windows.Controls.Primitives.Selector]::IsSelectedProperty, -not $out.Selected); & $settle
                $out.Flipped = & $hexOf $rect.Stroke
                $row.SetCurrentValue([System.Windows.Controls.Primitives.Selector]::IsSelectedProperty, $out.Selected); & $settle
            }
            [System.Windows.Controls.Validation]::ClearInvalid($expr); [System.Windows.Data.BindingOperations]::ClearBinding($row, $slot); $row.ClearValue([System.Windows.Controls.Validation]::ErrorTemplateProperty)
            $bd = $row.Template.FindName('Bd', $row)
            $out.Back = & $hexOf $bd.Background
            if ($bd.Background.Color.A -eq 0) { $out.Back = & $hexOf $win.TryFindResource('B.Window') }
            if ($out.Ring -and $out.Back) { $out.Ratio = [math]::Round([double](Get-MspkiGuiContrastRatio -Foreground $out.Ring -Background $out.Back), 2) }
            $out
        }
        $rows = New-Object System.Collections.ArrayList
        $look = {
            param([string]$theme, [string]$place, $row)
            $o = & $ring $row ($place -like 'Timeline*')
            [void]$rows.Add([pscustomobject]@{ Theme = $theme; Place = $place; Flipped = $o.Flipped; Drawn = $o.Drawn; Selected = $o.Selected; Ring = $o.Ring; Back = $o.Back; Ratio = $o.Ratio })
        }
        Select-MspkiGuiTab -Index 0; $ui.Tabs.SelectedItem = $ui.TabTimeline
        foreach ($n in 1..200) { & $settle; if ($ui.TlList.Items.Count -gt 1 -and $ui.TlList.IsVisible) { break }; Start-Sleep -Milliseconds 50 }
        foreach ($name in @('Light', 'Dark') + @($script:MspkiGuiContrastThemes.Keys | Sort-Object)) {
            if ($name -in 'Light', 'Dark') { Set-MspkiGuiTheme -Mode $name -Force } else { Set-MspkiGuiPalette -Window $win -Theme HighContrast -Colors $script:MspkiGuiContrastThemes[$name] }
            & $settle
            $nav = $ui.NavList.ItemContainerGenerator.ContainerFromItem($ui.NavList.SelectedItem)
            & $look $name 'page list, another page' $ui.NavList.ItemContainerGenerator.ContainerFromIndex(0)
            & $look $name 'page list, the page on show' $nav
            $ui.TlList.SelectedIndex = 0; $ui.TlList.ScrollIntoView($ui.TlList.Items[0]); & $settle
            & $look $name 'Timeline, the selected row' $ui.TlList.ItemContainerGenerator.ContainerFromItem($ui.TlList.SelectedItem)
        }
        # Back in the light theme the ring has the light theme's colour again.
        Set-MspkiGuiTheme -Mode Light -Force; & $settle
        $nav = $ui.NavList.ItemContainerGenerator.ContainerFromItem($ui.NavList.SelectedItem)
        & $look 'Light again' 'page list, the page on show' $nav
        $win.Close(); try { Stop-MspkiGuiWatchCheck } catch { $null = $_ }
        [pscustomobject]@{ Rows = $rows.ToArray() }
    }.ToString()
    $script:R = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Rel2d.FocusRing' -Value $script:R
    $script:Say = { param($rows) (@($rows | ForEach-Object { '{0}, {1}: ring {2} on {3} = {4}:1 (drawn {5}, selected {6})' -f $_.Theme, $_.Place, $_.Ring, $_.Back, $_.Ratio, $_.Drawn, $_.Selected }) -join "`n") }
}

Describe 'REL-2D (C3C-11): the focus ring on a selected row' {
    It 'can be measured in every palette, on the page on show, on another page and on a Timeline row' {
        $script:R.Rows.Count | Should -Be 19
        (& $script:Say @($script:R.Rows | Where-Object { -not $_.Drawn -or -not $_.Ring -or -not $_.Back })) | Should -Be ''
        (& $script:Say @($script:R.Rows | Where-Object { $_.Selected -ne ($_.Place -ne 'page list, another page') })) | Should -Be ''
    }
    It 'in <_> stands out from the row with 3:1 or more' -ForEach @('Light', 'Dark', 'Aquatic', 'Desert', 'Dusk', 'NightSky', 'Light again') {
        $theme = [string]$_
        $mine = @($script:R.Rows | Where-Object { $_.Theme -eq $theme })
        $mine.Count | Should -BeGreaterThan 0
        (& $script:Say @($mine | Where-Object { $_.Ratio -lt 3.0 })) | Should -Be ''
    }
    It 'in a contrast theme is the highlight''s own text colour on a selected row: system colours only' {
        . (Join-Path $script:RepoRoot 'src\Gui\GuiTheme.ps1')
        foreach ($name in $script:MspkiGuiContrastThemes.Keys) {
            foreach ($row in @($script:R.Rows | Where-Object { $_.Theme -eq $name -and $_.Selected })) {
                $row.Back | Should -Be $script:MspkiGuiContrastThemes[$name].Highlight -Because $row.Place
                $row.Ring | Should -Be $script:MspkiGuiContrastThemes[$name].HighlightText -Because $row.Place
            }
        }
    }
    It 'follows when the selection of the row under it changes while it is on show' {
        . (Join-Path $script:RepoRoot 'src\Gui\GuiTheme.ps1')
        foreach ($name in $script:MspkiGuiContrastThemes.Keys) {
            @($script:R.Rows | Where-Object { $_.Theme -eq $name -and $_.Place -like 'Timeline*' })[0].Flipped | Should -Be $script:MspkiGuiContrastThemes[$name].WindowText -Because $name
        }
    }
    It 'in the light and the dark theme has the colour it always had' {
        foreach ($want in @(@('Light', '#1B1B1B'), @('Dark', '#FFFFFF'), @('Light again', '#1B1B1B'))) {
            (@($script:R.Rows | Where-Object { $_.Theme -eq $want[0] } | ForEach-Object { $_.Ring } | Select-Object -Unique) -join ' ') | Should -Be $want[1]
        }
    }
}
