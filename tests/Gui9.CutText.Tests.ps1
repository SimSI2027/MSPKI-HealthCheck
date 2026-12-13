# GUI-9 item 3 (CHECK-3B C3B-08 and the window part of C3B-10; rubric lines A3, A10): a WHOLE-WINDOW audit of cut text. The real
# window, off-screen, in the 20 places of GUI-8's audit (eleven pages, five more views of "CAs and templates", the command palette
# and three sheets) and its three palettes (light, dark, high contrast) at the minimum size, and in the light palette also at
# 1280 x 672 (a 1920 x 1080 screen at 150 %, maximised) and at 1920 x 1080.
# The rule (the owner's): text is never cut where nobody can tell. Cut text ends in an ellipsis and its full text is in a tooltip
# (the accessible name of a text is always its full text), or it wraps. What counts as cut, and the limits of the audit, are said
# where the audit lives: $script:Gui9CutAudit in tests\Gui9.Shared.ps1.
# FIX-3C (CHECK-3C C3C-02): the two lists of certificates ("This computer" and the watch-list) are also looked at while they are ON SHOW
# when the window shrinks, after leaving the view and coming back, and after the window grows: every row is as wide as its list.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    # The two lists of certificates have rows (they were empty in this audit before FIX-3C), enough of them that a list fits at
    # 1920 x 1080 and scrolls at the minimum size, as a real one does, and one name in each that never fits
    # (in the watch-list the last one: a row below the fold is what kept the old width).
    $script:LongNames = {
        param($doc)
        foreach ($list in $doc.Inventory.LocalCertificates, $doc.Inventory.WatchList) {
            $list.Rows = @(foreach ($n in 1..$(if ([object]::ReferenceEquals($list, $doc.Inventory.WatchList)) { 2 } else { 3 })) {
                    foreach ($row in @($list.Rows)) {
                        $copy = $row.PSObject.Copy()
                        if ($n -gt 1 -and $null -ne $copy.PSObject.Properties['Address']) { $copy.Address = [string]$copy.Address -replace '^([^.]+)\.', ('$1-{0}.' -f $n) }
                        $copy
                    }
                })
        }
        @($doc.Inventory.LocalCertificates.Rows)[0].Subject = 'CN=a-very-long-host-name-for-a-certificate-of-this-computer-that-never-fits.emea.corp.example.test'
        @($doc.Inventory.WatchList.Rows)[-1].Address = 'a-very-long-host-name-of-a-web-server-on-the-watch-list.that-never-fits-either.emea.corp.example.test:443'
    }
    $runFile = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'out\estate') -Certificates -Change $script:LongNames

    $body = {
        # The 20 places of GUI-8's audit (tests\Gui8.Rubric.Tests.ps1), in the same order.
        $everywhere = {
            param([string]$label)
            foreach ($i in 0..10) {
                Select-MspkiGuiTab -Index $i; & $settle
                if ($i -eq 1 -and $ui.FindingsGrid.Items.Count -gt 0) { $ui.FindingsGrid.SelectedIndex = 0; & $settle }
                & $cutAudit ('{0} {1}' -f $label, [string]$ui.Tabs.SelectedItem.Name)
            }
            Select-MspkiGuiTab -Index 9; & $settle
            foreach ($mode in 'Templates', 'Addresses', 'Issued', 'Watch', 'Local') { Set-MspkiGuiPkiView -Mode $mode; & $settle; & $cutAudit ('{0} TabPki-{1}' -f $label, $mode) }
            Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
            Select-MspkiGuiTab -Index 0; & $settle
            Open-MspkiGuiPalette; & $settle; & $cutAudit ('{0} palette' -f $label); Close-MspkiGuiPalette -NoReturn; & $settle
            if (Open-MspkiGuiRightsSheet) { & $settle; & $cutAudit ('{0} sheet-rights' -f $label); [void](Close-MspkiGuiSheet); & $settle }
            [void](Open-MspkiGuiThresholdSheet); & $settle
            if ($ui.SheetLayer.Visibility -eq 'Visible') { & $cutAudit ('{0} sheet-thresholds' -f $label); [void](Close-MspkiGuiSheet); & $settle }
            foreach ($tp in @($g.Data.Inventory.CACertificates | ForEach-Object { [string]$_.Thumbprint } | Where-Object { $_ })) {
                if (Open-MspkiGuiCaCertSheet -Thumbprint $tp) { & $settle; & $cutAudit ('{0} sheet-certificate' -f $label); [void](Close-MspkiGuiSheet); & $settle; break }
            }
        }
        $minSize = Get-MspkiGuiSnapshotMinimumSize -Window $win
        $size = { param([double]$w, [double]$h) Set-MspkiGuiSnapshotLayout -Window $win -Width $w -Height $h; & $settle }
        Set-MspkiGuiTheme -Mode Light -Force; & $settle
        & $size $minSize.Width $minSize.Height; & $everywhere 'min Light'; & $mark 'min Light'
        & $size 1280 672; & $everywhere 'w150 Light'; & $mark 'w150 Light'
        & $size 1920 1080; & $everywhere 'fhd Light'; & $mark 'fhd Light'
        # C3C-02: the lists of certificates, on show while the window changes size.
        $rowBad = New-Object System.Collections.ArrayList; $rowSeen = @{ Rows = 0 }
        $rowsFit = {
            param([string]$label, $list)
            $sv = Find-MspkiGuiSnapshotVisual -Root $list -Test { param($v) $v -is [System.Windows.Controls.ScrollViewer] }
            foreach ($item in @($list.Items)) {
                $c = $list.ItemContainerGenerator.ContainerFromItem($item)
                if ($null -eq $c) { continue }
                $rowSeen.Rows++
                if ([math]::Abs([double]$c.ActualWidth - [double]$sv.ViewportWidth) -gt 1.0) { [void]$rowBad.Add(('{0}: a row is {1:N0} px wide in a list of {2:N0} px' -f $label, $c.ActualWidth, $sv.ViewportWidth)) }
            }
        }
        $listOf = @{ Local = $ui.PkiLocalList; Watch = $ui.PkiWatchList }
        foreach ($mode in 'Local', 'Watch') {
            & $size 1920 1080
            Select-MspkiGuiTab -Index 9; & $settle; Set-MspkiGuiPkiView -Mode $mode; & $settle
            & $size $minSize.Width $minSize.Height
            & $cutAudit ('shrunk Light TabPki-{0}' -f $mode); & $rowsFit ('shrunk ' + $mode) $listOf[$mode]
            Set-MspkiGuiPkiView -Mode Hierarchy; & $settle; Set-MspkiGuiPkiView -Mode $mode; & $settle
            & $cutAudit ('back Light TabPki-{0}' -f $mode); & $rowsFit ('back ' + $mode) $listOf[$mode]
            & $size 1280 672
            & $cutAudit ('grown Light TabPki-{0}' -f $mode); & $rowsFit ('grown ' + $mode) $listOf[$mode]
        }
        Set-MspkiGuiPkiView -Mode Hierarchy; & $settle; & $mark 'resized Light'
        & $size 1920 1080
        # Back to the minimum size from the largest: what a window shows after it was made smaller.
        & $size $minSize.Width $minSize.Height
        Set-MspkiGuiTheme -Mode Dark -Force; & $settle
        & $everywhere 'min Dark'; & $mark 'min Dark'
        Set-MspkiGuiPalette -Window $win -Theme HighContrast; $g.ThemeEffective = 'HighContrast'
        if ($null -ne $g.Score) { Update-MspkiGuiScoreView -Score $g.Score; Update-MspkiGuiActionView -Actions $g.Actions; Invoke-MspkiGuiMapDraw -Force }
        if ($null -ne $g.MapPageDrawn) { Update-MspkiGuiMapPage }
        & $settle
        & $everywhere 'min High'; & $mark 'min High'
        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]@{ Hard = $cutHard.ToArray(); Soft = $cutSoft.ToArray(); Text = [int]$cutCount.Text; Trimmed = [int]$cutCount.Trimmed; Places = [int]$cutCount.Places; Names = ($cutPlaces.ToArray() -join ', '); RowBad = $rowBad.ToArray(); RowsSeen = [int]$rowSeen.Rows }
    }.ToString()
    $script:R = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $script:Gui9Measure + "`n" + $script:Gui9CutAudit + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Gui9.CutText' -Value $script:R
}

Describe 'GUI-9 item 3: no text of the window is cut where nobody can tell (20 places, three palettes, three sizes)' {
    It 'looked at the 20 places in each palette at the minimum size, and in the light palette at two more sizes' {
        # 5 x 20, and the two lists of certificates three times each while the window changes size.
        $script:R.Places | Should -Be 106 -Because $script:R.Names
        $script:R.Text | Should -BeGreaterThan 15000
        # The audit sees text that ends in an ellipsis too (it is allowed, with a tooltip).
        $script:R.Trimmed | Should -BeGreaterThan 50
    }
    It 'no text is cut without an ellipsis' {
        (@($script:R.Hard) -join "`n") | Should -Be ''
    }
    It 'C3C-02: every row of the two lists of certificates is as wide as its list after the window shrank, after coming back and after it grew' {
        (@($script:R.RowBad) -join "`n") | Should -Be ''
        $script:R.RowsSeen | Should -BeGreaterThan 40
    }
    It 'every text that ends in an ellipsis has its full text in a tooltip' {
        (@($script:R.Soft) -join "`n") | Should -Be ''
    }
}
