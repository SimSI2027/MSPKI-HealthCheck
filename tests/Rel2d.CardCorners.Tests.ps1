# REL-2D (FIX-3C section 3, its last note): the rounded corners of the card that holds the lists of "CAs and templates". The watch-list
# and the "no results" panel cover what is behind them, and their square corners covered the card's rounded line: plain to see in
# a Windows contrast theme, where the line is all there is of the card. The window is drawn to a picture and the four corners of the card
# are compared, pixel by pixel, with the same card in the Hierarchy view, whose parts are see-through. Runs off-screen (TESTING.md).
$ErrorActionPreference = 'Stop'

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    $runFile = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'run') -Certificates
    $body = {
        try { $g.ThemeTimer.Stop() } catch { $null = $_ }
        $ui.Tabs.SelectedItem = $ui.TabPki; & $settle
        $card = $ui.PkiWatchPanel
        while ($null -ne $card -and -not ($card -is [System.Windows.Controls.Border] -and $card.CornerRadius.TopLeft -eq 8 -and $card.BorderThickness.Left -eq 1)) { $card = [System.Windows.Media.VisualTreeHelper]::GetParent($card) }
        $root = $win.FindName('RootBorder')
        # The four corners of the card as drawn: 9 x 9 pixels each, as text.
        $corners = {
            & $settle; $win.UpdateLayout()
            $w = [int][math]::Ceiling($root.ActualWidth); $h = [int][math]::Ceiling($root.ActualHeight)
            $bmp = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($w, $h, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
            $bmp.Render($root)
            $at = $card.TranslatePoint((New-Object System.Windows.Point(0, 0)), $root)
            $x0 = [int][math]::Round($at.X); $y0 = [int][math]::Round($at.Y); $cw = [int][math]::Round($card.ActualWidth); $ch = [int][math]::Round($card.ActualHeight); $n = 9
            $out = [ordered]@{ Size = ('{0}x{1}' -f $cw, $ch) }
            foreach ($c in @(@('top left', $x0, $y0), @('top right', ($x0 + $cw - $n), $y0), @('bottom left', $x0, ($y0 + $ch - $n)), @('bottom right', ($x0 + $cw - $n), ($y0 + $ch - $n)))) {
                $px = New-Object byte[] ($n * $n * 4)
                $bmp.CopyPixels((New-Object System.Windows.Int32Rect($c[1], $c[2], $n, $n)), $px, ($n * 4), 0)
                $out[$c[0]] = $px
            }
            $out
        }
        $rows = New-Object System.Collections.ArrayList
        foreach ($name in @('Light', 'Dark') + @($script:MspkiGuiContrastThemes.Keys | Sort-Object)) {
            if ($name -in 'Light', 'Dark') { Set-MspkiGuiTheme -Mode $name -Force } else { Set-MspkiGuiPalette -Window $win -Theme HighContrast -Colors $script:MspkiGuiContrastThemes[$name] }
            Set-MspkiGuiPkiView -Mode Hierarchy; $want = & $corners
            foreach ($view in 'Watch', 'Local', 'No results') {
                if ($view -eq 'No results') { Set-MspkiGuiPkiView -Mode Hierarchy; $ui.PkiEmptyPanel.Visibility = 'Visible' } else { Set-MspkiGuiPkiView -Mode $view }
                $got = & $corners
                foreach ($corner in 'top left', 'top right', 'bottom left', 'bottom right') {
                    $worst = 0; for ($i = 0; $i -lt $want[$corner].Length; $i++) { $d = [math]::Abs([int]$want[$corner][$i] - [int]$got[$corner][$i]); if ($d -gt $worst) { $worst = $d } }
                    $shade = @($want[$corner] | Select-Object -Unique).Count
                    [void]$rows.Add([pscustomobject]@{ Theme = $name; View = $view; Corner = $corner; Worst = $worst; Shades = $shade; SameSize = ($want.Size -eq $got.Size) })
                }
                $ui.PkiEmptyPanel.Visibility = 'Collapsed'
            }
        }
        $win.Close(); try { Stop-MspkiGuiWatchCheck } catch { $null = $_ }
        [pscustomobject]@{ Rows = $rows.ToArray() }
    }.ToString()
    $script:R = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Rel2d.CardCorners' -Value $script:R
}

Describe 'REL-2D: the rounded corners of the card of "CAs and templates"' {
    It 'looked at four corners in three views and six palettes, and each corner has a rounded line to compare' {
        $script:R.Rows.Count | Should -Be 72
        @($script:R.Rows | Where-Object { $_.Shades -lt 4 -or -not $_.SameSize }).Count | Should -Be 0
    }
    It 'are whole in the view <_>, in every palette' -ForEach @('Watch', 'Local', 'No results') {
        $view = [string]$_
        # A step of 2 in 255 is left for the way a line is blended with what is behind it.
        (@($script:R.Rows | Where-Object { $_.View -eq $view -and $_.Worst -gt 2 } | ForEach-Object { '{0}, {1}: {2} of 255' -f $_.Theme, $_.Corner, $_.Worst }) -join "`n") | Should -Be ''
    }
}
