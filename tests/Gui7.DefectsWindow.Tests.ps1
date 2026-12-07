# GUI-7 Priority 1: the defects of VERIFY-1 Part E (W-xx), the window side: the real window, off-screen, with the example.test fixture.
# Each test fails on the window before GUI-7. The pure side is tests\Gui7.Defects.Tests.ps1. Nothing is copied to the Windows clipboard
# (the window's clipboard function is replaced by a recorder in the test's runspace).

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

    # The fixture as an estate (it has addresses, as a real run has).
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $estate =Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($estate)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $estate -IssuedRows 40
    $run = Join-Path $estate 'results.json'
    [System.IO.File]::WriteAllText($run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))

    $script:R = Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $run, (Join-Path $TestDrive 'out')) -Script {
        param($folder, $module, $results, $outRoot)
        Import-Module $module -Force
        . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
        Import-MspkiGuiAssembly
        $script:Clip = New-Object System.Collections.ArrayList
        function Set-MspkiGuiClipboard { param([string]$Text) [void]$script:Clip.Add($Text); return $true }
        $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $results
        $g = $script:MspkiGui; $ui = $g.Ui
        $g.MapSync = $true
        $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
        $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
        & $settle
        $r = [ordered]@{}
        $inside = { param($el, $root) $p = $el; while ($null -ne $p) { if ([object]::ReferenceEquals($p, $root)) { return $true }; $n = [System.Windows.Media.VisualTreeHelper]::GetParent($p); if ($null -eq $n -and $p -is [System.Windows.FrameworkElement]) { $n = $p.Parent }; $p = $n }; return $false }

        # --- Static facts of the window as built ---
        # W-03: the words of "Show the findings with a fix script" wrap (they were cut to "Show th" at the minimum size).
        $r.FixFindingsWraps = ([string]$ui.TxtFixFindings.Parent.TextWrapping -eq 'Wrap')
        # W-20: the next steps of the error page come before the meaning and the causes.
        $stack = $ui.BtnErrLog.Parent.Parent
        $r.ErrActionsIndex = $stack.Children.IndexOf($ui.BtnErrLog.Parent)
        $r.ErrCausesIndex = $stack.Children.IndexOf($ui.WelcomeErrorCauses)
        $r.ErrMeaningIndex = $stack.Children.IndexOf($ui.TxtWelcomeErrorMeaning)
        # W-22: the zoom controls are not drawn over the map.
        $r.ZoomOverMap = [bool](& $inside $ui.MapZoomBar $ui.MapViewport)
        # W-27: a notice sits at the lower left of the page, not over the commands at the lower right.
        $r.ToastH = [string]$ui.ToastHost.HorizontalAlignment; $r.ToastV = [string]$ui.ToastHost.VerticalAlignment
        $r.ToastBottom = [double]$ui.ToastHost.Margin.Bottom
        # W-10: the icon column of the confidence has a name for a screen reader and a glyph, not the word "Sure".
        $r.ConfIconName = $(if ($ui.ColConfidenceIcon.Header -is [System.Windows.DependencyObject]) { [string][System.Windows.Automation.AutomationProperties]::GetName($ui.ColConfidenceIcon.Header) } else { '' })
        $r.ConfIconHeaderIsText = ($ui.ColConfidenceIcon.Header -is [string])

        # --- Findings at the minimum size (W-10, W-11) ---
        [void](Invoke-MspkiGuiShortcut -Key 'D2' -Ctrl $true -Alt $false -Shift $false); & $settle
        $r.ExportOnWithRows = [bool]$ui.BtnExport.IsEnabled
        $min = Get-MspkiGuiSnapshotMinimumSize -Window $win
        Set-MspkiGuiSnapshotLayout -Window $win -Width $min.Width -Height $min.Height; & $settle
        $r.MinSeverityShown = ($ui.ColSeverity.Visibility -eq 'Visible')
        $r.MinConfidenceShown = ($ui.ColConfidence.Visibility -eq 'Visible')
        $r.MinConfIconShown = ($ui.ColConfidenceIcon.Visibility -eq 'Visible')
        $r.MinMessageWidth = [double]$ui.ColMessage.ActualWidth
        $ui.FltText.Text = 'zzz-no-such-finding-zzz'; & $settle
        $r.RowsNoMatch = @($ui.FindingsGrid.Items).Count
        $r.ExportOnNoRows = [bool]$ui.BtnExport.IsEnabled
        $ui.FltText.Text = ''; & $settle
        $r.ExportOnAgain = [bool]$ui.BtnExport.IsEnabled

        # --- Addresses at the minimum size and at a normal size (W-13) ---
        Invoke-MspkiGuiPaletteAction -Action 'pki:a:all'; & $settle
        $r.AddrMinFilterBlock = ($ui.PkiAddrFilterBlock.Visibility -eq 'Visible')
        $r.AddrMinButton = ($ui.BtnPkiAddrFilters.Visibility -eq 'Visible')
        $r.AddrMinSearch = ($ui.FltPkiAddr.IsVisible)
        $ui.BtnPkiAddrFilters.IsChecked = $true; & $settle
        $r.AddrMinFilterBlockOpen = ($ui.PkiAddrFilterBlock.Visibility -eq 'Visible')
        $ui.BtnPkiAddrFilters.IsChecked = $false; & $settle
        # --- W-24: at the minimum size a name of the issued certificates takes a second line before it is cut ---
        Set-MspkiGuiPkiView -Mode Issued; & $settle
        $r.IssuedTag = [string]$ui.PkiIssuedGrid.Tag
        $row = Find-MspkiGuiSnapshotVisual -Root $ui.PkiIssuedGrid -Test { param($v) $v -is [System.Windows.Controls.DataGridRow] }
        $r.IssuedRowHeight = $(if ($null -ne $row) { [double]$row.ActualHeight } else { 0 })
        Clear-MspkiGuiSnapshotLayout -Window $win; & $settle
        $r.IssuedTagBig = [string]$ui.PkiIssuedGrid.Tag
        Set-MspkiGuiPkiView -Mode Addresses; & $settle
        $r.AddrBigFilterBlock = ($ui.PkiAddrFilterBlock.Visibility -eq 'Visible')
        $r.AddrBigButton = ($ui.BtnPkiAddrFilters.Visibility -eq 'Visible')

        # --- W-16: a value shows break hints, and a copy of selected text never carries them ---
        # An address without a space in it (one with a space is a sentence to the wrapping rule and wraps at its spaces).
        $pick = -1; $i = 0
        foreach ($it in $ui.PkiAddrGrid.Items) { if ($pick -lt 0 -and $it -is [System.Data.DataRowView] -and [string]$it['Url'] -notmatch '\s' -and [string]$it['Url'] -match '^https?://') { $pick = $i }; $i++ }
        $ui.PkiAddrGrid.SelectedIndex = [math]::Max(0, $pick); & $settle
        $hint = [string][char]0x200B
        $box = Find-MspkiGuiSnapshotVisual -Root $win -Test { param($v) $v -is [System.Windows.Controls.TextBox] -and $v.IsVisible -and $v.IsReadOnly -and ([string]$v.Text).Contains($hint) }.GetNewClosure()
        $r.HintBoxFound = ($null -ne $box)
        if ($null -ne $box) {
            [void]$box.Focus(); $box.SelectAll(); Wait-MspkiGuiIdle -Rounds 2
            $script:Clip.Clear()
            [System.Windows.Input.ApplicationCommands]::Copy.Execute($null, $box); Wait-MspkiGuiIdle -Rounds 2
            $r.CopyCalls = $script:Clip.Count
            $r.CopyHasHint = $(if ($script:Clip.Count -gt 0) { ([string]$script:Clip[0]).Contains($hint) -or ([string]$script:Clip[0]).Contains([string][char]0x2060) } else { $true })
            $r.CopyText = $(if ($script:Clip.Count -gt 0) { [string]$script:Clip[0] } else { '' })
        }

        # --- W-23: the selection of a filter box ends in an ellipsis when it does not fit ---
        [void](Invoke-MspkiGuiShortcut -Key 'D2' -Ctrl $true -Alt $false -Shift $false); & $settle
        $ui.FltSeverity.ApplyTemplate() | Out-Null; $ui.FltSeverity.UpdateLayout()
        $sel = Find-MspkiGuiSnapshotVisual -Root $ui.FltSeverity -Test { param($v) $v -is [System.Windows.Controls.TextBlock] -and [string]$v.TextTrimming -eq 'CharacterEllipsis' }
        $r.ComboTrims = ($null -ne $sel)

        # --- W-09: on the Overview the verdict of the next action is on its own line, the reason under it ---
        [void](Invoke-MspkiGuiShortcut -Key 'D1' -Ctrl $true -Alt $false -Shift $false); & $settle
        $why = Find-MspkiGuiSnapshotVisual -Root $win -Test { param($v) if ($v -isnot [System.Windows.Controls.TextBlock]) { return $false }; $b = [System.Windows.Data.BindingOperations]::GetBinding($v, [System.Windows.Controls.TextBlock]::TextProperty); $null -ne $b -and $null -ne $b.Path -and $b.Path.Path -eq 'VerdictWhy' }
        $r.VerdictWhyOwnBlock = ($null -ne $why)
        $r.VerdictWhyWraps = $(if ($null -ne $why) { [string]$why.TextWrapping -eq 'Wrap' } else { $false })

        # --- W-28: "Only problems" on the map fits the view again (the few nodes left sat in a corner) ---
        Invoke-MspkiGuiCommand -Name 'mapproblems'; & $settle
        $r.MapProblemsChecked = [bool]$ui.ChkMapProblems.IsChecked
        $b = $g.MapPageCanvas
        $r.MapHasBounds = ($null -ne $b -and [double]$b.Width -gt 0)
        if ($null -ne $b) {
            $s = [double]$ui.MapScale.ScaleX
            $r.MapContentW = [double]$b.Width * $s; $r.MapViewW = [double]$ui.MapViewport.ActualWidth
            $r.MapContentH = [double]$b.Height * $s; $r.MapViewH = [double]$ui.MapViewport.ActualHeight
        }

        # --- W-31: Enter on a finding in the palette leaves the keyboard on that finding's row ---
        $fid = [string]@($g.RowById.Keys | Sort-Object)[0]
        Open-MspkiGuiPalette; Wait-MspkiGuiIdle -Rounds 2
        Invoke-MspkiGuiPaletteAction -Action ('finding:' + $fid); & $settle
        $fe = [System.Windows.Input.Keyboard]::FocusedElement
        $r.PaletteFocusInGrid = [bool]($null -ne $fe -and (& $inside $fe $ui.FindingsGrid))
        $r.PaletteFocusType = $(if ($null -ne $fe) { $fe.GetType().Name } else { 'none' })

        $win.Close()
        [pscustomobject]$r
    }
    $script:R = @($script:R | Where-Object { $_ -is [pscustomobject] -and $null -ne $_.PSObject.Properties['FixFindingsWraps'] })[0]}

Describe 'GUI-7 defects in the real window' {
    It 'W-03: wraps the words of the "findings with a fix script" link' { $script:R.FixFindingsWraps | Should -BeTrue }
    It 'W-10: gives the message the room at the minimum size and names the confidence icon column' {
        $script:R.MinSeverityShown | Should -BeFalse
        $script:R.MinConfidenceShown | Should -BeFalse
        $script:R.MinConfIconShown | Should -BeFalse
        $script:R.MinMessageWidth | Should -BeGreaterOrEqual 290
        $script:R.ConfIconName | Should -Be 'Confidence'
        $script:R.ConfIconHeaderIsText | Should -BeFalse
    }
    It 'W-11: turns "Export filtered view" off when the filter leaves no row, and on again' {
        $script:R.ExportOnWithRows | Should -BeTrue
        $script:R.RowsNoMatch | Should -Be 0
        $script:R.ExportOnNoRows | Should -BeFalse
        $script:R.ExportOnAgain | Should -BeTrue
    }
    It 'W-13: keeps the Addresses filters behind one "Filters" button at the minimum size and shows them when there is room' {
        $script:R.AddrMinSearch | Should -BeTrue
        $script:R.AddrMinFilterBlock | Should -BeFalse
        $script:R.AddrMinButton | Should -BeTrue
        $script:R.AddrMinFilterBlockOpen | Should -BeTrue
        $script:R.AddrBigFilterBlock | Should -BeTrue
        $script:R.AddrBigButton | Should -BeFalse
    }
    It 'W-16: shows an address with break hints and copies selected text without them' {
        $script:R.HintBoxFound | Should -BeTrue
        $script:R.CopyCalls | Should -Be 1
        $script:R.CopyHasHint | Should -BeFalse
        $script:R.CopyText | Should -Not -BeNullOrEmpty
    }
    It 'W-20: puts the next steps of the error page before the meaning and the causes' {
        $script:R.ErrActionsIndex | Should -BeGreaterThan -1
        $script:R.ErrActionsIndex | Should -BeLessThan $script:R.ErrMeaningIndex
        $script:R.ErrActionsIndex | Should -BeLessThan $script:R.ErrCausesIndex
    }
    It 'W-22: keeps the zoom controls off the map' { $script:R.ZoomOverMap | Should -BeFalse }
    It 'W-23: trims the selection of a filter box with an ellipsis' { $script:R.ComboTrims | Should -BeTrue }
    It 'W-24: gives the names of the issued certificates two lines at the minimum size (and one line when they fit)' {
        $script:R.IssuedTag | Should -Be 'Wrap'
        $script:R.IssuedRowHeight | Should -BeGreaterOrEqual 46
    }
    It 'W-27: shows a notice at the lower left, above a table footer' {
        $script:R.ToastH | Should -Be 'Left'
        $script:R.ToastV | Should -Be 'Bottom'
        $script:R.ToastBottom | Should -BeGreaterOrEqual 48
    }
    It 'W-09: gives the reason of the next action its own wrapping line under the verdict' {
        $script:R.VerdictWhyOwnBlock | Should -BeTrue
        $script:R.VerdictWhyWraps | Should -BeTrue
    }
    It 'W-28: fits the map to the view when "Only problems" is turned on' {
        $script:R.MapProblemsChecked | Should -BeTrue
        $script:R.MapHasBounds | Should -BeTrue
        $script:R.MapContentW | Should -BeLessOrEqual ($script:R.MapViewW + 1)
        $script:R.MapContentH | Should -BeLessOrEqual ($script:R.MapViewH + 1)
        # Fitted: the content fills the view in at least one direction (it is not a small group in a corner), unless the zoom limit is reached.
        (($script:R.MapContentW -ge 0.6 * $script:R.MapViewW) -or ($script:R.MapContentH -ge 0.6 * $script:R.MapViewH)) | Should -BeTrue
    }
    It 'W-31: leaves the keyboard in the findings list after a finding is opened from the palette' {
        $script:R.PaletteFocusInGrid | Should -BeTrue -Because ('the focus was on ' + $script:R.PaletteFocusType)
    }
}
