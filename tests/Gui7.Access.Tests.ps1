# GUI-7 Priority 4: accessibility in code, in the real window (off-screen, the example.test fixture plus a sample watch-list and sample
# certificates of this computer). Four things:
#   1. Tab order: the Tab key is pressed as the window gets it (PreviewKeyDown and KeyDown on the focused element; unhandled, the next
#      Tab stop). A table is ONE stop; the new views go box, button, list, actions; a sheet goes content, actions, Close and stays inside.
#   2. Reach: on every page each button, box, picker and slider on show is reached with Tab alone.
#   3. Names: no control on show in the new views and sheets is unnamed or named by an engine type (the Fix3 audit, on the new screens).
#   4. Colours and size: with the high-contrast palette every colour drawn in the new screens is a Windows system colour; at the sizes
#      a 1920 x 1080 screen has at 125 % and 150 % scaling (1536 x 864 and 1280 x 720) nothing of the new screens is cut.
# Nothing is contacted, nothing is copied to the Windows clipboard, and the window is closed by the test.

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
    $estate = Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($estate)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $estate -IssuedRows 40 -Certificates
    $listed = $doc.Findings[0].PSObject.Copy()
    $listed.Id = 'F9801'; $listed.Category = 'NDES'; $listed.Role = 'NDESEndpoint'; $listed.Target = 'ndes01.corp.example.test'; $listed.Status = 'Pass'; $listed.StatusCode = 'OK'; $listed.Confidence = 'Confirmed'
    $listed.Sources = @('AD:Templates', 'User:WatchAddress'); $listed.EntityIds = @()
    $listed.Message = 'NDES on ndes01.corp.example.test answers. Confirmed through an address you listed (http://ndes01.corp.example.test/scep).'
    $doc.Findings = @($doc.Findings) + $listed
    $run = Join-Path $estate 'results.json'
    [System.IO.File]::WriteAllText($run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    $script:SubThumb = [string](@($doc.Inventory.CACertificates | Where-Object { $_.CAName -eq 'Example-Sub-CA2' })[0].Thumbprint)

    $script:OutRoot = Join-Path $TestDrive 'out'
    $script:R = Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $run, $script:OutRoot, $script:SubThumb) -Script {
        param($folder, $module, $results, $outRoot, $subThumb)
        Import-Module $module -Force
        . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
        Import-MspkiGuiAssembly
        function Set-MspkiGuiClipboard { param([string]$Text) return $true }
        function Show-MspkiGuiMessage { param($Text, $Title, $Icon) Write-Output ('MESSAGEBOX: ' + $Text) }
        $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $results
        $g = $script:MspkiGui; $ui = $g.Ui
        $g.MapSync = $true
        $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
        $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
        & $settle
        $r = [ordered]@{}

        # ---------------------------------------------------------------------------------------------------------------- helpers
        $parentOf = {
            param($p)
            $n = $null
            if ($p -is [System.Windows.Media.Visual] -or $p -is [System.Windows.Media.Media3D.Visual3D]) { $n = [System.Windows.Media.VisualTreeHelper]::GetParent($p) }
            if ($null -eq $n -and $p -is [System.Windows.FrameworkElement]) { $n = $p.Parent }
            if ($null -eq $n -and $p -is [System.Windows.FrameworkContentElement]) { $n = $p.Parent }
            return $n
        }
        $isIn = { param($el, $root) $q = $el; while ($null -ne $q) { if ([object]::ReferenceEquals($q, $root)) { return $true }; $q = & $parentOf $q }; return $false }
        # The window's own name of the control an element belongs to (never a name inside a control template).
        $token = {
            param($el)
            $q = $el
            while ($null -ne $q) {
                if ($q -is [System.Windows.FrameworkElement] -and [string]$q.Name -and [object]::ReferenceEquals($win.FindName([string]$q.Name), $q)) { return [string]$q.Name }
                $q = & $parentOf $q
            }
            return '?'
        }
        $focused = { [System.Windows.Input.Keyboard]::FocusedElement }
        # One press of Tab (or Shift+Tab: the modifier cannot be made in-process, so the handlers get the key and the move goes back).
        $press = {
            param([string]$Direction = 'Next')
            $f = & $focused
            if ($null -eq $f) { return }
            $src = [System.Windows.PresentationSource]::FromVisual($win); $handled = $false
            if ($Direction -eq 'Next') {
                foreach ($ev in @([System.Windows.Input.Keyboard]::PreviewKeyDownEvent, [System.Windows.Input.Keyboard]::KeyDownEvent)) {
                    $ka = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $src, 0, [System.Windows.Input.Key]::Tab); $ka.RoutedEvent = $ev
                    $f.RaiseEvent($ka); if ($ka.Handled) { $handled = $true; break }
                }
            }
            else {
                $ka = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $src, 0, [System.Windows.Input.Key]::Tab); $ka.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
                $f.RaiseEvent($ka); $handled = [bool]$ka.Handled
            }
            if (-not $handled) { [void]$f.MoveFocus((New-Object System.Windows.Input.TraversalRequest([System.Windows.Input.FocusNavigationDirection]$Direction))) }
            Wait-MspkiGuiIdle -Rounds 1
        }
        # The names of the next stops from a control.
        $stops = {
            param($start, [int]$count)
            [void]$start.Focus(); Wait-MspkiGuiIdle -Rounds 1
            $seq = New-Object System.Collections.ArrayList
            for ($i = 0; $i -lt $count; $i++) { & $press; [void]$seq.Add((& $token (& $focused))) }
            return @($seq)
        }
        $click = { param($b) $b.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); & $settle }
        $firstCell = { param($grid) $grid.UpdateLayout(); Find-MspkiGuiSnapshotVisual -Root $grid -Test { param($v) $v -is [System.Windows.Controls.DataGridCell] -and $v.IsVisible -and $v.Focusable } }

        # ------------------------------------------------------------------------------------------------ 1. a table is one Tab stop
        $tables = [ordered]@{}
        $tableCase = {
            param([string]$key, $grid, $before)
            $t = [ordered]@{ Rows = [int]$grid.Items.Count }
            # Into the table and out of it again.
            $t.FromBefore = @(& $stops $before 2)
            # From a cell: forward and back both leave the table.
            $cell = & $firstCell $grid
            $t.HasCell = ($null -ne $cell)
            if ($null -ne $cell) {
                [void]$cell.Focus(); Wait-MspkiGuiIdle -Rounds 1; & $press 'Next'
                $t.NextLeaves = (-not (& $isIn (& $focused) $grid)); $t.NextTo = & $token (& $focused)
                [void]$cell.Focus(); Wait-MspkiGuiIdle -Rounds 1; & $press 'Previous'
                $t.BackLeaves = (-not (& $isIn (& $focused) $grid)); $t.BackTo = & $token (& $focused)
            }
            $tables[$key] = [pscustomobject]$t
        }
        Select-MspkiGuiTab -Index 1; & $settle
        & $tableCase 'Findings' $ui.FindingsGrid $ui.FltConfidence
        # Grouped by category: each group's header is a stop (to fold it), and its rows are one stop.
        $ui.ChkGroup.IsChecked = $true; & $click $ui.ChkGroup
        $seq = New-Object System.Collections.ArrayList
        [void]$ui.FltConfidence.Focus(); Wait-MspkiGuiIdle -Rounds 1
        for ($i = 0; $i -lt 80; $i++) {
            & $press; $f = & $focused
            if (-not (& $isIn $f $ui.FindingsGrid)) { break }
            $what = 'other'
            $q = $f; while ($null -ne $q -and -not [object]::ReferenceEquals($q, $ui.FindingsGrid)) { if ($q -is [System.Windows.Controls.DataGridCell]) { $what = 'row'; break }; if ($q -is [System.Windows.Controls.Primitives.ToggleButton]) { $what = 'header'; break }; $q = & $parentOf $q }
            [void]$seq.Add($what)
        }
        $r.GroupStops = @($seq)
        $gv = [System.Windows.Data.CollectionViewSource]::GetDefaultView($ui.FindingsGrid.ItemsSource)
        $r.GroupCount = $(if ($null -ne $gv -and $null -ne $gv.Groups) { [int]$gv.Groups.Count } else { 0 })
        $r.GroupLeft = (-not (& $isIn (& $focused) $ui.FindingsGrid))
        $ui.ChkGroup.IsChecked = $false; & $click $ui.ChkGroup
        $r.UngroupedMode = [string][System.Windows.Input.KeyboardNavigation]::GetTabNavigation($ui.FindingsGrid)

        Select-MspkiGuiTab -Index 9; & $settle
        Set-MspkiGuiPkiView -Mode Templates; & $settle
        & $tableCase 'Templates' $ui.PkiGrid $ui.FltPkiPurpose
        Set-MspkiGuiPkiView -Mode Issued; & $settle
        & $tableCase 'Issued' $ui.PkiIssuedGrid $ui.FltPkiIssuedCa
        Set-MspkiGuiPkiView -Mode Addresses; & $settle
        & $tableCase 'Addresses' $ui.PkiAddrGrid $ui.ChipPkiAddrNot
        $r.Tables = [pscustomobject]$tables

        # --------------------------------------------------------------------------------------- 1. the Watch-list and "This computer"
        Set-MspkiGuiPkiView -Mode Watch; & $settle
        [void](Add-MspkiGuiWatchEntry -Address 'portal.corp.example.test'); & $settle
        $r.WatchSelected = ($null -ne $ui.PkiWatchList.SelectedItem)
        $r.WatchFromSwitch = @(& $stops $ui.RbPkiLocal 7)
        Set-MspkiGuiPkiView -Mode Local; & $settle
        $ui.PkiLocalList.SelectedIndex = 0; & $settle
        $r.LocalFromSwitch = @(& $stops $ui.RbPkiLocal 3)

        # ------------------------------------------------------------------------------------------------------- 1. the three sheets
        $sheetWalk = {
            param([int]$max)
            $first = & $focused
            $o = [ordered]@{ Start = (& $token $first); Stops = (New-Object System.Collections.ArrayList); Outside = 0; Back = $false }
            for ($i = 0; $i -lt $max; $i++) {
                & $press; $f = & $focused
                if (-not (& $isIn $f $ui.SheetCard)) { $o.Outside++ }
                if ([object]::ReferenceEquals($f, $first)) { $o.Back = $true; break }
                [void]$o.Stops.Add((& $token $f))
            }
            $o.Stops = @($o.Stops)
            return [pscustomobject]$o
        }
        Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
        [void](Open-MspkiGuiThresholdSheet); & $settle
        $r.SheetThresholds = & $sheetWalk 30
        [void](Close-MspkiGuiSheet)
        [void](Open-MspkiGuiRightsSheet); & $settle
        $r.SheetRights = & $sheetWalk 12
        [void](Close-MspkiGuiSheet)
        [void](Open-MspkiGuiCaCertSheet -Thumbprint $subThumb); & $settle
        $r.SheetCert = & $sheetWalk 30
        [void](Close-MspkiGuiSheet); & $settle

        # ----------------------------------------------------------------------------------- 2. every control is reached with Tab alone
        $unreached = New-Object System.Collections.ArrayList
        $reachInfo = [ordered]@{}
        $reach = {
            param([string]$page)
            $win.UpdateLayout(); Wait-MspkiGuiIdle -Rounds 2
            $seen = New-Object 'System.Collections.Generic.HashSet[object]'
            [void]$ui.BtnRun.Focus(); Wait-MspkiGuiIdle -Rounds 1
            $first = & $focused; [void]$seen.Add($first)
            $closed = $false; $n = 0
            for ($i = 0; $i -lt 600; $i++) {
                & $press; $n++
                $f = & $focused
                if ($null -eq $f) { break }
                if ([object]::ReferenceEquals($f, $first)) { $closed = $true; break }
                [void]$seen.Add($f)
            }
            $reachInfo[$page] = ('{0} stops, {1}' -f $n, $(if ($closed) { 'back at the start' } else { 'NO WAY BACK' }))
            if (-not $closed) { [void]$unreached.Add(('{0}: Tab never came back to the first control in 600 presses' -f $page)) }
            # Every button, box, picker and slider on show (not the ones inside a row of a list, a table or a tree: arrow keys go there).
            $walk = New-Object System.Collections.Stack; $walk.Push($win)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                if ($el -is [System.Windows.Controls.ListBoxItem] -or $el -is [System.Windows.Controls.DataGridRow] -or $el -is [System.Windows.Controls.TreeViewItem] -or $el -is [System.Windows.Controls.Primitives.DataGridColumnHeader] -or $el -is [System.Windows.Controls.Primitives.ScrollBar] -or $el -is [System.Windows.Controls.ComboBox] -or $el -is [System.Windows.Controls.Primitives.TextBoxBase] -or $el -is [System.Windows.Controls.Slider]) {
                    if (($el -is [System.Windows.Controls.ComboBox] -or $el -is [System.Windows.Controls.Primitives.TextBoxBase] -or $el -is [System.Windows.Controls.Slider]) -and $el.IsEnabled -and $el.Focusable -and -not $seen.Contains($el)) {
                        [void]$unreached.Add(('{0}: {1} "{2}"' -f $page, (& $token $el), [string][System.Windows.Automation.AutomationProperties]::GetName($el)))
                    }
                    continue
                }
                # The four buttons of the title bar are not Tab stops, as in every Windows title bar: the window's own keys do their
                # work (Alt+F4, Alt+Space, Windows+arrow), and the theme is a command of the palette (Ctrl+K), checked below.
                if ($el -is [System.Windows.Controls.Primitives.ButtonBase] -and $el.IsEnabled -and $el.Focusable -and -not $seen.Contains($el) -and @('BtnMin', 'BtnMax', 'BtnClose', 'BtnTheme') -notcontains [string]$el.Name) {
                    [void]$unreached.Add(('{0}: {1} "{2}"' -f $page, (& $token $el), [string][System.Windows.Automation.AutomationProperties]::GetName($el)))
                }
                if ($el -is [System.Windows.Media.Visual] -or $el -is [System.Windows.Media.Media3D.Visual3D]) {
                    $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                    for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
                }
            }
        }
        foreach ($pg in @(@(0, 'Overview'), @(1, 'Findings'), @(2, 'Map'), @(3, 'Timeline'), @(4, 'Objects'), @(5, 'Services'), @(6, 'History'), @(7, 'Log'), @(8, 'Learn'), @(9, 'CAs')) ) {
            Select-MspkiGuiTab -Index $pg[0]; & $settle
            if ($pg[0] -eq 1) { Show-MspkiGuiFinding -Id 'F9801'; & $settle }
            if ($pg[0] -eq 9) { Set-MspkiGuiPkiView -Mode Hierarchy; & $settle }
            & $reach $pg[1]
        }
        foreach ($m in 'Templates', 'Issued', 'Addresses', 'Watch', 'Local') { Set-MspkiGuiPkiView -Mode $m; & $settle; & $reach ('CAs-' + $m) }
        # The run options open (the thresholds button is in them).
        Select-MspkiGuiTab -Index 0; & $settle
        $ui.ExpOptions.IsExpanded = $true; & $settle
        & $reach 'Overview-options'
        $r.ThresholdsInOptions = [bool]$ui.BtnThresholds.IsVisible
        $ui.ExpOptions.IsExpanded = $false; & $settle
        $r.Unreached = @($unreached)
        $r.ThemeCommands = @(Get-MspkiGuiPaletteCommand | ForEach-Object { [string]$_.Title } | Where-Object { $_ -like 'Theme:*' })
        $r.ReachInfo = @($reachInfo.Keys | ForEach-Object { '{0}: {1}' -f $_, $reachInfo[$_] })

        # ----------------------------------------------------------------------------------- 3. names, on the new views and the sheets
        $bad = New-Object System.Collections.ArrayList
        $peers = [ordered]@{}
        $audit = {
            param([string]$page, $root)
            $win.UpdateLayout(); Wait-MspkiGuiIdle -Rounds 2
            $walk = New-Object System.Collections.Stack; $walk.Push($root)
            $n = 0
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                if ($el -is [System.Windows.UIElement]) {
                    $p = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($el)
                    if ($null -ne $p) {
                        $n++
                        $nm = [string]$p.GetName()
                        $what = '{0} | {1} | {2} | {3} | {4}' -f $page, $p.GetAutomationControlType(), $p.GetClassName(), $nm, $(if ($el -is [System.Windows.FrameworkElement]) { $el.Name } else { '' })
                        if ($nm -match 'System\.|@\{|DataRowView') { [void]$bad.Add('TYPE NAME: ' + $what) }
                        elseif (-not $nm.Trim() -and $el.Focusable -and $el.IsEnabled -and $p.IsKeyboardFocusable()) { [void]$bad.Add('NO NAME: ' + $what) }
                    }
                }
                if ($el -is [System.Windows.Media.Visual] -or $el -is [System.Windows.Media.Media3D.Visual3D]) {
                    $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                    for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
                }
            }
            $peers[$page] = $n
        }
        & $audit 'Overview and the read-only bar' $win
        $ui.ExpOptions.IsExpanded = $true; & $settle; & $audit 'Run options' $win; $ui.ExpOptions.IsExpanded = $false; & $settle
        Select-MspkiGuiTab -Index 1; & $settle; Show-MspkiGuiFinding -Id 'F9801'; & $settle; & $audit 'Finding with a listed address' $win
        Select-MspkiGuiTab -Index 9; & $settle
        Set-MspkiGuiPkiView -Mode Watch; & $settle
        $ui.PkiWatchList.SelectedIndex = 0; & $settle; & $audit 'Watch-list' $win
        $ui.PkiWatchList.SelectedItem = $null; & $settle; & $audit 'Watch-list, nothing selected' $win
        Set-MspkiGuiPkiView -Mode Local; & $settle
        $ui.PkiLocalList.SelectedIndex = 0; & $settle; & $audit 'This computer' $win
        Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
        [void](Open-MspkiGuiCaCertSheet -Thumbprint $subThumb); & $settle; & $audit 'Sheet: CA certificate' $win; [void](Close-MspkiGuiSheet)
        [void](Open-MspkiGuiThresholdSheet); & $settle; & $audit 'Sheet: thresholds' $win
        $tb = @(Get-MspkiGuiSheetBox); $tb[0].Text = '60'; $tb[1].Text = '90'; Wait-MspkiGuiIdle -Rounds 2
        Invoke-MspkiGuiSheetAction -What Primary; & $settle; & $audit 'Sheet: thresholds refused' $win
        $r.RefusedStatus = [string]$ui.TxtSheetStatus.Text
        $r.RefusedStatusLive = [string][System.Windows.Automation.AutomationProperties]::GetLiveSetting($ui.TxtSheetStatus)
        [void](Close-MspkiGuiSheet); $g.Thresholds = @{}; Update-MspkiGuiThresholdSummary
        [void](Open-MspkiGuiThresholdSheet -OfRun); & $settle; & $audit 'Sheet: thresholds of the run' $win; [void](Close-MspkiGuiSheet)
        [void](Open-MspkiGuiRightsSheet); & $settle; & $audit 'Sheet: rights' $win; [void](Close-MspkiGuiSheet); & $settle
        $r.Bad = @($bad)
        $r.Peers = @($peers.Keys | ForEach-Object { '{0}: {1}' -f $_, $peers[$_] })
        $r.BarName = [string][System.Windows.Automation.AutomationProperties]::GetName($ui.ReadOnlyBar)
        $r.BarButtonName = [string][System.Windows.Automation.AutomationProperties]::GetName($ui.BtnReadOnlyRun)

        # ------------------------------------------------------------- 4a. at 125 % and 150 % of a 1920 x 1080 screen nothing is cut
        $cut = New-Object System.Collections.ArrayList
        $sizes = [ordered]@{}
        $root = $win.Content
        $fit = {
            param([string]$where, $scope)
            $win.UpdateLayout(); Wait-MspkiGuiIdle -Rounds 2
            $walk = New-Object System.Collections.Stack; $walk.Push($scope)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                # What sits in a scrolling area that has more to show is reached by scrolling, not cut.
                if ($el -is [System.Windows.Controls.ScrollViewer] -and ($el.ScrollableHeight -gt 0.5 -or $el.ScrollableWidth -gt 0.5)) { continue }
                if (($el -is [System.Windows.Controls.Primitives.ButtonBase] -or $el -is [System.Windows.Controls.Primitives.TextBoxBase] -or $el -is [System.Windows.Controls.ComboBox]) -and $el.ActualWidth -gt 0) {
                    $b = $el.TransformToAncestor($root).TransformBounds((New-Object System.Windows.Rect(0, 0, $el.ActualWidth, $el.ActualHeight)))
                    if ($b.Left -lt -0.5 -or $b.Top -lt -0.5 -or $b.Right -gt ($root.ActualWidth + 0.5) -or $b.Bottom -gt ($root.ActualHeight + 0.5)) {
                        [void]$cut.Add(('{0}: {1} "{2}" at {3:0},{4:0} to {5:0},{6:0}' -f $where, (& $token $el), [string][System.Windows.Automation.AutomationProperties]::GetName($el), $b.Left, $b.Top, $b.Right, $b.Bottom))
                    }
                    # A button's own words are not cut either (a trimmed TextBlock inside a button that asked for more room).
                    if ($el -is [System.Windows.Controls.Primitives.ButtonBase]) {
                        $tbk = Find-MspkiGuiSnapshotVisual -Root $el -Test { param($v) $v -is [System.Windows.Controls.TextBlock] -and $v.IsVisible -and [string]$v.Text -match '[A-Za-z]{2}' -and $v.TextTrimming -eq 'None' -and $v.TextWrapping -eq 'NoWrap' -and ($v.DesiredSize.Width - $v.Margin.Left - $v.Margin.Right) -gt ($v.ActualWidth + 1.5) }
                        if ($null -ne $tbk) { [void]$cut.Add(('{0}: the words of {1} "{2}" are cut' -f $where, (& $token $el), [string]$tbk.Text)) }
                    }
                }
                if ($el -is [System.Windows.Media.Visual] -or $el -is [System.Windows.Media.Media3D.Visual3D]) {
                    $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                    for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
                }
            }
        }
        $inRoot = {
            param($el)
            $b = $el.TransformToAncestor($root).TransformBounds((New-Object System.Windows.Rect(0, 0, $el.ActualWidth, $el.ActualHeight)))
            return ($b.Left -ge -0.5 -and $b.Top -ge -0.5 -and $b.Right -le ($root.ActualWidth + 0.5) -and $b.Bottom -le ($root.ActualHeight + 0.5))
        }
        foreach ($sz in @(@('125', 1536.0, 864.0), @('150', 1280.0, 720.0))) {
            Set-MspkiGuiSnapshotLayout -Window $win -Width $sz[1] -Height $sz[2]; & $settle
            $s = [ordered]@{}
            Select-MspkiGuiTab -Index 0; & $settle; & $fit ($sz[0] + ' Overview') $root
            $s.BarHeight = [double]$ui.ReadOnlyBar.ActualHeight
            $s.BarInside = [bool](& $inRoot $ui.ReadOnlyBar)
            Select-MspkiGuiTab -Index 1; & $settle; Show-MspkiGuiFinding -Id 'F9801'; & $settle; & $fit ($sz[0] + ' Findings') $root
            $sv = Find-MspkiGuiSnapshotVisual -Root $ui.FindingsGrid -Test { param($v) $v -is [System.Windows.Controls.ScrollViewer] }
            $s.FindingRows = $(if ($null -ne $sv -and $ui.FindingsGrid.Items.Count -gt 0) { [int][math]::Floor($sv.ViewportHeight) } else { -1 })
            $s.WhenShown = [bool]$ui.TxtReadOnlyWhen.IsVisible
            Select-MspkiGuiTab -Index 9; & $settle
            Set-MspkiGuiPkiView -Mode Watch; & $settle
            $ui.PkiWatchList.SelectedIndex = 0; & $settle; & $fit ($sz[0] + ' Watch-list') $root
            $s.WatchFooter = [bool](& $inRoot $ui.BtnPkiWatchCopy)
            $s.Segments = [bool]((& $inRoot $ui.RbPkiHier) -and (& $inRoot $ui.RbPkiLocal))
            Set-MspkiGuiPkiView -Mode Local; & $settle
            $ui.PkiLocalList.SelectedIndex = 0; & $settle; & $fit ($sz[0] + ' This computer') $root
            Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
            $sheets = New-Object System.Collections.ArrayList
            foreach ($open in @({ Open-MspkiGuiCaCertSheet -Thumbprint $subThumb }, { Open-MspkiGuiThresholdSheet }, { Open-MspkiGuiThresholdSheet -OfRun }, { Open-MspkiGuiRightsSheet })) {
                [void](& $open); & $settle
                & $fit ($sz[0] + ' sheet ' + [string]$g.Sheet.Kind) $ui.SheetCard
                [void]$sheets.Add(([bool]$ui.SheetLayer.IsVisible -and (& $inRoot $ui.SheetCard) -and (& $inRoot $ui.BtnSheetDone) -and (& $inRoot $ui.BtnSheetClose)))
                [void](Close-MspkiGuiSheet); & $settle
            }
            $s.Sheets = @($sheets)
            $sizes[$sz[0]] = [pscustomobject]$s
        }
        Clear-MspkiGuiSnapshotLayout -Window $win; & $settle
        $r.Cut = @($cut)
        $r.Sizes = [pscustomobject]$sizes

        # --------------------------------------------------- 4b. high contrast: every colour drawn in the new screens is a system colour
        $sys = New-Object 'System.Collections.Generic.HashSet[string]'
        foreach ($pi in [System.Windows.SystemColors].GetProperties([System.Reflection.BindingFlags]'Public,Static')) { if ($pi.PropertyType -eq [System.Windows.Media.Color]) { [void]$sys.Add($pi.GetValue($null, $null).ToString()) } }
        $win.Resources.MergedDictionaries[0] = (Import-MspkiGuiPalette -Theme HighContrast)
        & $settle
        $odd = New-Object System.Collections.ArrayList
        $seenColours = @{ N = 0 }
        $colours = {
            param([string]$where, $scope)
            $win.UpdateLayout(); Wait-MspkiGuiIdle -Rounds 2
            $walk = New-Object System.Collections.Stack; $walk.Push($scope)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                $brushes = @()
                if ($el -is [System.Windows.Controls.TextBlock]) { $brushes = @(@('Foreground', $el.Foreground), @('Background', $el.Background)) }
                elseif ($el -is [System.Windows.Controls.Border]) { $brushes = @(@('Background', $el.Background), @('BorderBrush', $(if ($el.BorderThickness.Left + $el.BorderThickness.Top + $el.BorderThickness.Right + $el.BorderThickness.Bottom -gt 0) { $el.BorderBrush } else { $null }))) }
                elseif ($el -is [System.Windows.Controls.Panel]) { $brushes = @(, @('Background', $el.Background)) }
                elseif ($el -is [System.Windows.Shapes.Shape]) { $brushes = @(@('Fill', $el.Fill), @('Stroke', $(if ($el.StrokeThickness -gt 0) { $el.Stroke } else { $null }))) }
                foreach ($b in $brushes) {
                    $br = $b[1]
                    if ($br -is [System.Windows.Media.SolidColorBrush] -and $br.Color.A -gt 0 -and $br.Opacity -gt 0) {
                        $seenColours.N++
                        if (-not $sys.Contains($br.Color.ToString())) { [void]$odd.Add(('{0}: {1} {2} of {3} "{4}"' -f $where, $b[0], $br.Color, $el.GetType().Name, (& $token $el))) }
                    }
                    elseif ($null -ne $br -and -not ($br -is [System.Windows.Media.SolidColorBrush])) { [void]$odd.Add(('{0}: {1} of {2} "{3}" is a {4}' -f $where, $b[0], $el.GetType().Name, (& $token $el), $br.GetType().Name)) }
                }
                if ($el -is [System.Windows.Media.Visual] -or $el -is [System.Windows.Media.Media3D.Visual3D]) {
                    $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                    for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
                }
            }
        }
        Select-MspkiGuiTab -Index 0; & $settle
        & $colours 'Read-only bar' $ui.ReadOnlyBar
        Select-MspkiGuiTab -Index 1; & $settle; Show-MspkiGuiFinding -Id 'F9801'; & $settle
        & $colours 'Finding with a listed address' $ui.FindingHost
        Select-MspkiGuiTab -Index 9; & $settle
        Set-MspkiGuiPkiView -Mode Watch; & $settle
        $ui.PkiWatchList.SelectedIndex = 0; & $settle
        & $colours 'Watch-list' $ui.PkiWatchPanel; & $colours 'Watch-list details' $ui.PkiHost
        Set-MspkiGuiPkiView -Mode Local; & $settle
        $ui.PkiLocalList.SelectedIndex = 0; & $settle
        & $colours 'This computer' $ui.PkiLocalPanel; & $colours 'This computer details' $ui.PkiHost
        Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
        foreach ($open in @({ Open-MspkiGuiCaCertSheet -Thumbprint $subThumb }, { Open-MspkiGuiThresholdSheet }, { Open-MspkiGuiRightsSheet })) {
            [void](& $open); & $settle
            & $colours ('Sheet ' + [string]$g.Sheet.Kind) $ui.SheetCard
            [void](Close-MspkiGuiSheet); & $settle
        }
        $r.Odd = @($odd | Sort-Object -Unique)
        $r.ColoursSeen = [int]$seenColours.N

        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]$r
    }
    $script:Msg = @($script:R | Where-Object { $_ -is [string] -and $_ -like 'MESSAGEBOX:*' })
    $script:W = @($script:R | Where-Object { $_ -isnot [string] })[-1]
}

Describe 'GUI-7 Priority 4: a table is one Tab stop' {
    It 'opened the window without a Windows message box' { $script:Msg.Count | Should -Be 0 }
    It 'enters the <Name> table with one Tab and leaves it with the next' -ForEach @(
        @{ Name = 'Findings'; Grid = 'FindingsGrid'; After = '^BtnExport$' }
        @{ Name = 'Templates'; Grid = 'PkiGrid'; After = '^BtnPkiTpl' }
        @{ Name = 'Issued'; Grid = 'PkiIssuedGrid'; After = '^BtnPki(Columns|Issued)' }
        @{ Name = 'Addresses'; Grid = 'PkiAddrGrid'; After = '^BtnPkiAddr' }
    ) {
        $t = $script:W.Tables.$Name
        $t.Rows | Should -BeGreaterThan 2
        $t.FromBefore[0] | Should -Be $Grid
        $t.FromBefore[1] | Should -Match $After
    }
    It 'leaves the <Name> table from a cell, forward and back' -ForEach @(
        @{ Name = 'Findings'; Before = '^FltConfidence$' }
        @{ Name = 'Templates'; Before = '^FltPkiPurpose$' }
        @{ Name = 'Issued'; Before = '^FltPkiIssuedCa$' }
        @{ Name = 'Addresses'; Before = '^ChipPkiAddrNot$' }
    ) {
        $t = $script:W.Tables.$Name
        $t.HasCell | Should -BeTrue
        $t.NextLeaves | Should -BeTrue
        $t.BackLeaves | Should -BeTrue
        $t.BackTo | Should -Match $Before
    }
    It 'grouped by category, stops on each group''s header and once in its rows' {
        $script:W.GroupCount | Should -BeGreaterThan 1
        $script:W.GroupLeft | Should -BeTrue
        @($script:W.GroupStops | Where-Object { $_ -eq 'header' }).Count | Should -Be $script:W.GroupCount
        @($script:W.GroupStops | Where-Object { $_ -eq 'row' }).Count | Should -Be $script:W.GroupCount
        @($script:W.GroupStops | Where-Object { $_ -eq 'other' }).Count | Should -Be 0
        $script:W.UngroupedMode | Should -Be 'Once'
    }
}

Describe 'GUI-7 Priority 4: the new views and the sheets go in reading order' {
    It 'Watch-list: the box, Add, the list, then the actions of the selected address, then its details' {
        $script:W.WatchSelected | Should -BeTrue
        ($script:W.WatchFromSwitch -join ' ') | Should -Be 'TxtPkiWatchAdd BtnPkiWatchAdd PkiWatchList BtnPkiWatchCheck BtnPkiWatchRemove BtnPkiWatchCopy PkiHost'
    }
    It 'This computer: the list, Copy, then the details' {
        ($script:W.LocalFromSwitch -join ' ') | Should -Be 'PkiLocalList BtnPkiLocalCopy PkiHost'
    }
    It 'thresholds sheet: the nine boxes, the actions, Close; Tab stays inside the sheet and comes back to the first box' {
        $s = $script:W.SheetThresholds
        $s.Start | Should -Be 'SheetFields'
        ($s.Stops -join ' ') | Should -Be ((@('SheetFields') * 8 + @('BtnSheetPrimary', 'BtnSheetSecond', 'BtnSheetCopy', 'BtnSheetDone', 'BtnSheetClose', 'SheetScroll')) -join ' ')
        $s.Outside | Should -Be 0
        $s.Back | Should -BeTrue
    }
    It 'rights sheet: the table, Copy, Done, Close, and back' {
        $s = $script:W.SheetRights
        $s.Start | Should -Be 'SheetScroll'
        ($s.Stops -join ' ') | Should -Be 'BtnSheetCopy BtnSheetDone BtnSheetClose'
        $s.Outside | Should -Be 0
        $s.Back | Should -BeTrue
    }
    It 'CA certificate sheet: Close is the last stop and Tab stays inside' {
        $s = $script:W.SheetCert
        $s.Outside | Should -Be 0
        $s.Back | Should -BeTrue
        $s.Start | Should -Be 'SheetScroll'
        ($s.Stops -join ' ') | Should -Be 'BtnSheetCopy BtnSheetDone BtnSheetClose'
    }
}

Describe 'GUI-7 Priority 4: every control is reached with Tab alone' {
    It 'comes back to the first control on every page (no trap)' {
        @($script:W.ReachInfo | Where-Object { $_ -match 'NO WAY BACK' }) | Should -BeNullOrEmpty
        @($script:W.ReachInfo).Count | Should -Be 16
    }
    It 'reaches every button, box, picker and slider on show' {
        $script:W.Unreached | Should -BeNullOrEmpty
    }
    It 'shows the thresholds button when the run options are open' { $script:W.ThresholdsInOptions | Should -BeTrue }
    It 'offers the theme, whose button is in the title bar, as three commands of the palette' { @($script:W.ThemeCommands).Count | Should -Be 3 }
}

Describe 'GUI-7 Priority 4: names on the new screens' {
    It 'finds no engine type name and no unnamed control on the new views and sheets' {
        $script:W.Bad | Should -BeNullOrEmpty
        @($script:W.Peers).Count | Should -Be 11
    }
    It 'names the read-only bar by its whole sentence and its button by what it does' {
        $script:W.BarName | Should -Match 'Read-only report'
        $script:W.BarName | Should -Match 'Fix scripts are off'
        $script:W.BarButtonName | Should -Match 'Run the check now'
    }
    It 'says a refused threshold where a screen reader hears it' {
        $script:W.RefusedStatus | Should -Not -BeNullOrEmpty
        $script:W.RefusedStatusLive | Should -Match 'Polite|Assertive'
    }
}

Describe 'GUI-7 Priority 4: the layout at 125 % and 150 % scaling of a 1920 x 1080 screen' {
    It 'cuts no button, box or picker and none of a button''s words' {
        $script:W.Cut | Should -BeNullOrEmpty
    }
    It 'at <Scale> %: the bar is inside and slim, the Findings table shows eight rows or more, the new views and every sheet fit' -ForEach @(
        @{ Scale = '125' }, @{ Scale = '150' }
    ) {
        $s = $script:W.Sizes.$Scale
        $s.BarInside | Should -BeTrue
        $s.BarHeight | Should -BeGreaterThan 20
        $s.BarHeight | Should -BeLessOrEqual 30 -Because 'one line: at 125 % the date fits on it, at 150 % (a low window) the date is left to the tooltip'
        $s.WhenShown | Should -Be ($Scale -eq '125')
        $s.FindingRows | Should -BeGreaterOrEqual 8
        $s.WatchFooter | Should -BeTrue
        $s.Segments | Should -BeTrue
        @($s.Sheets).Count | Should -Be 4
        @($s.Sheets | Where-Object { -not $_ }) | Should -BeNullOrEmpty
    }
}

Describe 'GUI-7 Priority 4: high contrast follows the system colours' {
    It 'draws the new screens with Windows system colours only' {
        $script:W.ColoursSeen | Should -BeGreaterThan 200
        $script:W.Odd | Should -BeNullOrEmpty
    }
}
