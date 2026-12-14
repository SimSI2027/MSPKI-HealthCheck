# GUI-8 Priority 2, the window side: the real window, off-screen, showing the "Quantum Readiness" page (docs\PQC-DESIGN.md section 8)
# for three results files: an administrator's run and a normal user's run of the small post-quantum estate (the engine's own model,
# tests\Gui8.QuantumEstate.ps1), and results without the section. The stage stepper with its one next step; the 2026 to 2040 timeline
# with the 2030 and 2035 lines and one bar per CA certificate (a bar opens the CA certificate sheet); the hierarchy cards with their
# chips and their one fact; the inventory (filters, one Tab stop, sorted from the keyboard); plan and learning cards with sources; the
# CSV and JSON exports; partial evidence said plainly; high contrast; the minimum size, 125 % and 150 %. Nothing here changes the PKI
# score and nothing offers a fix script (owner decision D53). The pure side is tests\Gui8.Quantum.Tests.ps1.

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
    . (Join-Path $PSScriptRoot 'Gui8.QuantumEstate.ps1')
    $script:Fixture = [System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8)
    # A results file: the example.test fixture, with the Quantum Readiness model of an estate and the estate's CA certificates added
    # (so a bar can open its CA certificate sheet). No estate = results without the section.
    $script:WriteRun = {
        param([string]$Name, $Estate)
        $runFolder = Join-Path $TestDrive ('out\' + $Name)
        [void][System.IO.Directory]::CreateDirectory($runFolder)
        $doc = ConvertFrom-MspkiJson -Text $script:Fixture
        $model = $null
        if ($null -ne $Estate) {
            $model = (& $script:Analyze $Estate).Model
            $doc.Inventory | Add-Member -NotePropertyName QuantumReadiness -NotePropertyValue $model -Force
            $certs = @($Estate.Discovery.Inventory.CACertificates | ForEach-Object { $_ | Select-Object -Property * -ExcludeProperty Certificate })
            $doc.Inventory.CACertificates = @(@($doc.Inventory.CACertificates) + $certs)
        }
        $file = Join-Path $runFolder 'results.json'
        [System.IO.File]::WriteAllText($file, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
        [pscustomobject]@{ Path = $file; Folder = $runFolder; Model = $model }
    }
    $script:AdminRun = & $script:WriteRun 'admin' (& $script:Estate)
    # The normal user's run; the CAs did not give their publication addresses either, so stage 2 cannot be proven (D100).
    $script:UserEstate = & $script:Estate -StandardUser; foreach ($c in $script:UserEstate.Discovery.Inventory.EnterpriseCAs) { $c.Properties = $null }
    $script:UserRun = & $script:WriteRun 'user' $script:UserEstate
    $script:PlainRun = & $script:WriteRun 'plain' $null
    $script:OutRoot = Join-Path $TestDrive 'out'

    $script:R = Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $script:AdminRun.Path, $script:UserRun.Path, $script:PlainRun.Path, $script:OutRoot) -Script {
        param($folder, $module, $admin, $user, $plain, $outRoot)
        Import-Module $module -Force
        . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
        Import-MspkiGuiAssembly
        # Nothing leaves the test: the clipboard, a message box and the Findings page's "show this finding" are recorded instead.
        $script:Copied = New-Object System.Collections.ArrayList
        $script:Messages = New-Object System.Collections.ArrayList
        $script:Asked = New-Object System.Collections.ArrayList
        function Set-MspkiGuiClipboard { param([string]$Text) [void]$script:Copied.Add($Text); return $true }
        function Show-MspkiGuiMessage { param([string]$Text, [string]$Title) [void]$script:Messages.Add($Text) }
        function Show-MspkiGuiFinding { param([string]$Id) [void]$script:Asked.Add($Id) }
        $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $admin
        $g = $script:MspkiGui; $ui = $g.Ui
        $g.MapSync = $true
        $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
        $settle = { Wait-MspkiGuiIdle -Rounds 3 }
        & $settle
        $r = [ordered]@{}

        # Helpers: every visible visual under an element that passes a test (in document order), the words of a text block (its runs
        # included), every word under an element, a click, and a key.
        $all = {
            param($top, [scriptblock]$test)
            $out = New-Object System.Collections.ArrayList
            $st = New-Object System.Collections.Stack
            $st.Push($top)
            while ($st.Count -gt 0) {
                $el = $st.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                if (& $test $el) { [void]$out.Add($el) }
                if ($el -is [System.Windows.Media.Visual]) { $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el); for ($i = $c - 1; $i -ge 0; $i--) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) } }
            }
            $out.ToArray()
        }
        $isButton = { param($v) $v -is [System.Windows.Controls.Primitives.ButtonBase] }
        $isText = { param($v) $v -is [System.Windows.Controls.TextBlock] }
        $wordsOf = { param($tb) (New-Object System.Windows.Documents.TextRange($tb.ContentStart, $tb.ContentEnd)).Text }
        $words = { param($top) (@(& $all $top $isText) | ForEach-Object { & $wordsOf $_ } | Where-Object { $_ }) -join ' | ' }
        $click = { param($b) $b.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, $b))); Wait-MspkiGuiIdle -Rounds 2 }
        $key = { param([string]$k, [bool]$ctrl = $false) $used = Invoke-MspkiGuiShortcut -Key $k -Ctrl $ctrl -Alt $false -Shift $false; Wait-MspkiGuiIdle -Rounds 2; [bool]$used }
        $nameOf = { param($el) [string][System.Windows.Automation.AutomationProperties]::GetName($el) }
        $sheetOpen = { ($ui.SheetLayer.Visibility -eq 'Visible') }
        $ratio = { param($a, $b) [double](Get-MspkiGuiContrastRatio -Foreground ('#{0:X2}{1:X2}{2:X2}' -f $a.R, $a.G, $a.B) -Background ('#{0:X2}{1:X2}{2:X2}' -f $b.R, $b.G, $b.B)) }

        # ------------------------------------------------------------------ the Overview's line opens the page
        Select-MspkiGuiTab -Index 0; & $settle
        $r.OvVisible = [bool]$ui.OvQuantum.IsVisible
        $r.OvWords = & $words $ui.OvQuantum
        & $click $ui.BtnOvQuantum; & $settle
        $r.OvOpens = [string]$ui.Tabs.SelectedItem.Name
        $r.NavSelected = [string]$ui.NavList.SelectedItem.Tag
        $view = $g.Quantum.View
        $r.State = [string]$view.State

        # ------------------------------------------------------------------ the stage stepper and the next step
        $r.Headline = [string]$ui.TxtQrHeadline.Text
        $r.Next = [string]$ui.TxtQrNext.Text
        $r.Steps = [int]$ui.QrSteps.Items.Count
        $r.StepNames = @($ui.QrSteps.Items | ForEach-Object { '{0}:{1}' -f [string]$_.Name, [string]$_.State })
        $r.StageWords = & $words $ui.QrStageCard
        $r.PartialShown = [bool]$ui.QrPartial.IsVisible
        $r.PillShown = [bool]$ui.QrStagePill.IsVisible

        # ------------------------------------------------------------------ the timeline: lines, bars, a bar opens the sheet
        $bars = @(& $all $ui.QrBars { param($v) $v -is [System.Windows.Controls.Button] })
        $r.Bars = $bars.Count
        $r.BarIds = @($bars | ForEach-Object { [string]$_.Tag })
        $r.BarNames = @($bars | ForEach-Object { & $nameOf $_ })
        $r.BarsTab = [string][System.Windows.Input.KeyboardNavigation]::GetTabNavigation($ui.QrBars)
        $r.BarsFocusable = (@($bars | Where-Object { -not $_.Focusable }).Count -eq 0)
        $r.Line1 = [string]$ui.TxtQrLine1.Text; $r.Line2 = [string]$ui.TxtQrLine2.Text
        $r.TimelineWords = & $words $ui.QrTimelineCard
        $axis = [double]$ui.QrLines.ActualWidth
        $lines = @(& $all $ui.QrLines { param($v) $v -is [System.Windows.Shapes.Line] })
        $r.Lines = $lines.Count
        $r.LineDashes = @($lines | ForEach-Object { [int]$_.StrokeDashArray.Count })
        $r.LineAt = @($lines | ForEach-Object { $b = $_.TransformToAncestor($ui.QrLines).TransformBounds((New-Object System.Windows.Rect(0, 0, $_.ActualWidth, $_.ActualHeight))); [math]::Round($b.Right / $axis, 3) })
        # Where each bar starts and ends on the axis (0 = 1 Jan 2026, 1 = the end of 2040).
        $r.BarSpans = @($bars | ForEach-Object { $b = $_.TransformToVisual($ui.QrLines).TransformBounds((New-Object System.Windows.Rect(0, 0, $_.ActualWidth, $_.ActualHeight))); [pscustomobject]@{ Id = [string]$_.Tag; From = [math]::Round($b.Left / $axis, 3); To = [math]::Round($b.Right / $axis, 3) } })
        & $click $bars[0]
        $r.BarSheet = [bool](& $sheetOpen)
        $r.BarSheetWords = & $words $ui.SheetCard
        $r.BarName = [string]@($view.Timeline.Rows)[0].Name
        [void](Close-MspkiGuiSheet); & $settle

        # ------------------------------------------------------------------ hierarchy cards and their chips
        $chips = @(& $all $ui.QrHierarchies { param($v) $v -is [System.Windows.Controls.Button] })
        $r.Chips = $chips.Count
        $r.ChipNames = @($chips | ForEach-Object { & $nameOf $_ })
        $r.HierarchyCards = [int]$ui.QrHierarchies.Items.Count
        $r.HierarchyWords = & $words $ui.QrHierarchies
        & $click $chips[-1]
        $r.ChipSheet = [bool](& $sheetOpen)
        [void](Close-MspkiGuiSheet); & $settle

        # ------------------------------------------------------------------ the inventory: filters, search, sort, keyboard
        $r.Rows = [int]$ui.QrGrid.Items.Count
        $r.ShowingAll = [string]$ui.TxtQrShowing.Text
        $r.GridTab = [string][System.Windows.Input.KeyboardNavigation]::GetTabNavigation($ui.QrGrid)
        $r.Classes = @($ui.CmbQrClass.Items | ForEach-Object { [string]$_ })
        $r.SortChoices = @($ui.CmbQrSort.Items | ForEach-Object { [string]$_ })
        $r.SortStart = '{0}/{1}' -f [string]$g.Quantum.SortBy, [bool]$g.Quantum.Descending
        $rowBox = $ui.QrGrid.ItemContainerGenerator.ContainerFromIndex(0)
        $r.RowSay = $(if ($null -ne $rowBox) { & $nameOf $rowBox } else { '' })
        $ui.CmbQrClass.SelectedIndex = 1; & $settle
        $r.ClassPick = [string]$ui.CmbQrClass.SelectedItem
        $r.ClassRows = [int]$ui.QrGrid.Items.Count
        $r.ClassOthers = @($ui.QrGrid.Items | Where-Object { [string]$_.ClassLabel -ne [string]$ui.CmbQrClass.SelectedItem }).Count
        $r.ShowingSome = [string]$ui.TxtQrShowing.Text
        $r.ClearOn = [bool]$ui.BtnQrClear.IsEnabled
        $ui.FltQr.Text = 'no-such-item-text'; & $settle
        $r.NoMatch = [bool]$ui.QrGridEmpty.IsVisible
        $r.NoMatchText = [string]$ui.TxtQrGridEmpty.Text
        & $click $ui.BtnQrEmptyClear; & $settle
        $r.AfterClear = '{0}|{1}|{2}' -f [int]$ui.QrGrid.Items.Count, [string]$ui.FltQr.Text, [int]$ui.CmbQrClass.SelectedIndex
        # Ctrl+F goes to the search; Esc empties it.
        [void]$ui.NavList.Focus()
        $r.CtrlFUsed = & $key 'F' $true
        $r.CtrlF = [bool]$ui.FltQr.IsKeyboardFocused
        $ui.FltQr.Text = 'ML-DSA'; & $settle
        $r.SearchRows = [int]$ui.QrGrid.Items.Count
        [void](& $key 'Escape')
        $r.EscText = [string]$ui.FltQr.Text
        # The "Sort by" box and the order button (both reached with Tab) sort the table.
        $ordered = { param([object[]]$v, [bool]$down) $ok = $true; for ($i = 1; $i -lt $v.Count; $i++) { $c = [string]::CompareOrdinal([string]$v[$i - 1], [string]$v[$i]); if (($down -and $c -lt 0) -or (-not $down -and $c -gt 0)) { $ok = $false } }; $ok }
        $stamp = { @($ui.QrGrid.Items | Where-Object { $null -ne $_.ValidTo } | ForEach-Object { ([datetime]$_.ValidTo).ToString('yyyyMMddHHmmss') }) }
        $ui.CmbQrSort.SelectedIndex = 7; & $settle
        $r.SortBox = '{0}/{1}' -f [string]$g.Quantum.SortBy, [bool]$g.Quantum.Descending
        $r.SortBoxOrdered = & $ordered (& $stamp) $false
        $ui.BtnQrSortDir.IsChecked = $true; & $click $ui.BtnQrSortDir
        $r.SortDown = '{0}/{1}' -f [string]$g.Quantum.SortBy, [bool]$g.Quantum.Descending
        $r.SortDownOrdered = & $ordered (& $stamp) $true
        $r.SortDirText = [string]$ui.TxtQrSortDir.Text
        $r.SortArrow = [string]$ui.QrGrid.Columns[7].SortDirection
        $r.SortControlsTab = ([bool]$ui.CmbQrSort.IsTabStop -and [bool]$ui.CmbQrSort.Focusable -and [bool]$ui.BtnQrSortDir.IsTabStop -and [bool]$ui.BtnQrSortDir.Focusable)
        # A column heading sorts too (the same order, shown in the box).
        $heads = @(& $all $ui.QrGrid { param($v) $v -is [System.Windows.Controls.Primitives.DataGridColumnHeader] -and $null -ne $v.Column })
        $head = @($heads | Where-Object { [string]$_.Column.SortMemberPath -eq 'Name' })[0]
        $invoke = {
            param($h)
            foreach ($ev in [System.Windows.Input.Keyboard]::KeyDownEvent, [System.Windows.Input.Keyboard]::KeyUpEvent) {
                $ke = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, [System.Windows.PresentationSource]::FromVisual($h), 0, [System.Windows.Input.Key]::Space)
                $ke.RoutedEvent = $ev
                $h.RaiseEvent($ke)
            }
            Wait-MspkiGuiIdle -Rounds 2
        }
        & $invoke $head
        $r.HeadSort = '{0}/{1}/{2}' -f [string]$g.Quantum.SortBy, [bool]$g.Quantum.Descending, [int]$ui.CmbQrSort.SelectedIndex
        $r.HeadOrdered = & $ordered @($ui.QrGrid.Items | ForEach-Object { ([string]$_.Name).ToLowerInvariant() }) $false
        & $invoke $head
        $r.HeadSortAgain = '{0}/{1}' -f [string]$g.Quantum.SortBy, [bool]$g.Quantum.Descending
        $r.GridScrollsSideways = $false
        $inner = Find-MspkiGuiQuantumScroll -Root $ui.QrGrid
        if ($null -ne $inner) { $r.GridScrollsSideways = ($inner.ScrollableWidth -gt 0.5) }
        # Enter on the row of a CA certificate opens its sheet; on a CRL's row it does nothing.
        Clear-MspkiGuiQuantumFilter; Set-MspkiGuiQuantumSort -SortBy 'ClassOrder'; & $settle
        $enter = {
            param($row)
            $ui.QrGrid.SelectedItem = $row; $ui.QrGrid.ScrollIntoView($row); $ui.QrGrid.UpdateLayout(); [void]$ui.QrGrid.Focus()
            $ke = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, [System.Windows.PresentationSource]::FromVisual($ui.QrGrid), 0, [System.Windows.Input.Key]::Enter)
            $ke.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
            $ui.QrGrid.RaiseEvent($ke); Wait-MspkiGuiIdle -Rounds 2
            $open = [bool](& $sheetOpen); [void](Close-MspkiGuiSheet); Wait-MspkiGuiIdle -Rounds 1
            $open
        }
        $caRow = @($ui.QrGrid.Items | Where-Object { $_.IsCaCertificate })[0]
        $crlRow = @($ui.QrGrid.Items | Where-Object { -not $_.IsCaCertificate })[0]
        $r.CaRows = @($ui.QrGrid.Items | Where-Object { $_.IsCaCertificate }).Count
        $r.EnterCa = $(if ($null -ne $caRow) { & $enter $caRow } else { $false })
        $r.EnterCrl = $(if ($null -ne $crlRow) { & $enter $crlRow } else { $true })

        # ------------------------------------------------------------------ CSV and JSON export, into the run's folder only
        $filesOf = { @(Get-ChildItem -LiteralPath $outRoot -Recurse -File | ForEach-Object { $_.FullName }) }
        $before = & $filesOf
        $csv = [string](Export-MspkiGuiQuantumInventory -Format Csv); & $settle
        & $click $ui.BtnQrExportJson; & $settle
        $json = [string]$g.LastExport
        $r.CsvPath = $csv; $r.JsonPath = $json
        $r.NewFiles = @(& $filesOf | Where-Object { $before -notcontains $_ })
        $r.CsvText = $(if ($csv -and (Test-Path -LiteralPath $csv)) { [System.IO.File]::ReadAllText($csv, [System.Text.Encoding]::UTF8) } else { '' })
        $r.CsvBom = $(if ($csv -and (Test-Path -LiteralPath $csv)) { (([System.IO.File]::ReadAllBytes($csv) | Select-Object -First 3 | ForEach-Object { '{0:X2}' -f $_ }) -join '') } else { '' })
        $r.JsonText = $(if ($json -and (Test-Path -LiteralPath $json)) { [System.IO.File]::ReadAllText($json, [System.Text.Encoding]::UTF8) } else { '' })
        $r.EngineCsv = [string](& (Get-Module MspkiHealthCheck) { param($m, $v) Add-MspkiCsvToolVersion -Csv (ConvertTo-MspkiQuantumInventoryCsv -Model $m) -ToolVersion $v } $view.Model ([string]$g.Data.RunInfo.ToolVersion))
        $r.ExportButtons = ([bool]$ui.BtnQrExportCsv.IsEnabled -and [bool]$ui.BtnQrExportJson.IsEnabled)
        $r.Messages = @($script:Messages)

        # ------------------------------------------------------------------ plan cards, learning cards, sources
        $planButtons = @(& $all $ui.QrPlan $isButton)
        $r.PlanCards = [int]$ui.QrPlan.Items.Count
        $r.PlanIds = @($ui.QrPlan.Items | ForEach-Object { [string]$_.Id })
        $r.PlanWords = & $words $ui.QrPlan
        $sources = @($planButtons | Where-Object { [string]$_.Tag -match '^https?://' })
        $finds = @($planButtons | Where-Object { [string]$_.Tag -and [string]$_.Tag -notmatch '^https?://' })
        $r.PlanSources = $sources.Count; $r.PlanFindButtons = $finds.Count
        if ($sources.Count -gt 0) { & $click $sources[0]; $r.Copied = [string]@($script:Copied)[-1]; $r.CopiedWanted = [string]$sources[0].Tag; $r.SourceName = & $nameOf $sources[0] }
        if ($finds.Count -gt 0) { & $click $finds[0]; $r.Asked = [string]@($script:Asked)[-1]; $r.AskedWanted = [string]@($ui.QrPlan.Items)[0].FindingId }
        $learnButtons = @(& $all $ui.QrLearn $isButton)
        $r.LearnCards = [int]$ui.QrLearn.Items.Count
        $r.LearnSources = $learnButtons.Count
        $r.LearnNotAddress = @($learnButtons | Where-Object { [string]$_.Tag -notmatch '^https?://' }).Count
        $r.LearnWords = & $words $ui.QrLearn
        $r.CoverageWords = & $words $ui.QrCoverageCard
        $r.ClassRowsShown = [int]$ui.QrClasses.Items.Count
        # No button of the page copies, saves or runs a script (D53).
        $r.ScriptButtons = @(& $all $ui.QrBody $isButton | Where-Object { ((& $nameOf $_) + ' ' + (& $words $_) + ' ' + [string]$_.Content) -match '(?i)fix script|copy script|run script|save script' }).Count

        # ------------------------------------------------------------------ the page list, the palette and F6
        Select-MspkiGuiTab -Index 0; & $settle
        Invoke-MspkiGuiPaletteAction -Action 'page:10'; & $settle
        $r.PalettePage = [string]$ui.Tabs.SelectedItem.Name
        $navItem = @($ui.NavList.Items | Where-Object { [string]$_.Tag -eq 'TabQuantum' })[0]
        $r.NavItem = ($null -ne $navItem)
        $r.NavName = $(if ($null -ne $navItem) { & $nameOf $navItem } else { '' })
        [void]$ui.NavList.Focus()
        $n = 0; while (-not $ui.QrScroll.IsKeyboardFocusWithin -and $n -lt 6) { [void](& $key 'F6'); $n++ }
        $r.F6 = [bool]$ui.QrScroll.IsKeyboardFocusWithin

        # ------------------------------------------------------------------ sizes: the minimum, 150 % and 125 % of 1920x1080
        $layout = {
            param([double]$w, [double]$h)
            Set-MspkiGuiSnapshotLayout -Window $win -Width $w -Height $h; & $settle
            $ui.QrScroll.ScrollToTop(); & $settle
            $o = [ordered]@{ Width = [double]$ui.QrScroll.ActualWidth; PageSideways = ($ui.QrScroll.ScrollableWidth -gt 0.5); PageScrolls = ($ui.QrScroll.ScrollableHeight -gt 0.5); GridSideways = $false
                Columns = @($ui.QrGrid.Columns | Where-Object { $_.Visibility -eq 'Visible' } | ForEach-Object { [string]$_.SortMemberPath }); NameWidth = [double]$ui.QrGrid.Columns[0].ActualWidth
                CardColumns = 0; Outside = @(); Cut = @(); AxisWidth = [double]$ui.QrLines.ActualWidth; Steps = 0; Kinds = 0; KindsUnder = 0; GridRows = 0 }
            $sv = Find-MspkiGuiQuantumScroll -Root $ui.QrGrid
            if ($null -ne $sv) { $o.GridSideways = ($sv.ScrollableWidth -gt 0.5) }
            $panel = Find-MspkiGuiQuantumPanel -List $ui.QrHierarchies
            if ($null -ne $panel) { $o.CardColumns = [int]$panel.Columns }
            $bodyW = [double]$ui.QrBody.ActualWidth
            $outside = New-Object System.Collections.ArrayList; $cut = New-Object System.Collections.ArrayList
            foreach ($el in @(& $all $ui.QrBody { param($v) $v -is [System.Windows.FrameworkElement] -and $v.ActualWidth -gt 0 -and $v.ActualHeight -gt 0 })) {
                # Rows and cells of the table scroll inside the table; everything else must stand inside the page's width.
                $inGrid = $false; $p = $el; while ($null -ne $p -and -not [object]::ReferenceEquals($p, $ui.QrBody)) { if ([object]::ReferenceEquals($p, $ui.QrGrid)) { $inGrid = $true; break }; $p = [System.Windows.Media.VisualTreeHelper]::GetParent($p) }
                if (-not $inGrid -and ($el -is [System.Windows.Controls.Primitives.ButtonBase] -or $el -is [System.Windows.Controls.Primitives.TextBoxBase] -or $el -is [System.Windows.Controls.ComboBox] -or $el -is [System.Windows.Controls.TextBlock])) {
                    $b = $el.TransformToAncestor($ui.QrBody).TransformBounds((New-Object System.Windows.Rect(0, 0, $el.ActualWidth, $el.ActualHeight)))
                    if ($b.Left -lt -0.5 -or $b.Right -gt ($bodyW + 12.5)) { [void]$outside.Add(('{0} {1:0} to {2:0} of {3:0}' -f $el.GetType().Name, $b.Left, $b.Right, $bodyW)) }
                }
                if (-not $inGrid -and $el -is [System.Windows.Controls.TextBlock]) {
                    $clip = [System.Windows.Controls.Primitives.LayoutInformation]::GetLayoutClip($el)
                    if ($null -ne $clip -and (($el.RenderSize.Height - $clip.Bounds.Height) -gt 1.5 -or ($el.TextTrimming -eq 'None' -and ($el.RenderSize.Width - $clip.Bounds.Width) -gt 1.5))) { $t = & $wordsOf $el; if ($t.Length -gt 40) { $t = $t.Substring(0, 40) }; [void]$cut.Add($t) }
                }
            }
            $o.Outside = $outside.ToArray(); $o.Cut = $cut.ToArray()
            # The kind of item in the name cell (shown when the Item column is hidden), counted over the rows on screen.
            $ui.QrGrid.UpdateLayout()
            $o.GridRows = @(& $all $ui.QrGrid { param($v) $v -is [System.Windows.Controls.DataGridRow] }).Count
            $o.Kinds = @(& $all $ui.QrGrid { param($v) $v -is [System.Windows.Controls.TextBlock] -and [string]$v.Name -eq 'Kind' -and [string]$v.Text }).Count
            # ... and it stands UNDER the name, from the cell's left edge, so the name has the whole width of the cell.
            $o.KindsUnder = @(& $all $ui.QrGrid { param($v) $v -is [System.Windows.Controls.TextBlock] -and [string]$v.Name -eq 'Kind' -and [string]$v.Text } | Where-Object { $at = $_.TranslatePoint((New-Object System.Windows.Point(0, 0)), [System.Windows.Media.VisualTreeHelper]::GetParent($_)); $at.X -lt 1 -and $at.Y -gt 8 }).Count
            $o.Steps = @(& $all $ui.QrSteps { param($v) $v -is [System.Windows.Controls.TextBlock] -and [string]$v.Name -eq 'StepState' }).Count
            # D101: the line under each stage name is on the page itself, in full.
            $o.Meanings = @(& $all $ui.QrSteps { param($v) $v -is [System.Windows.Controls.TextBlock] -and [string]$v.Name -eq 'StepMeaning' -and $v.ActualHeight -gt 0 } | ForEach-Object { [string]$_.Text })
            [pscustomobject]$o
        }
        $r.AtMin = & $layout ([double]$win.MinWidth) ([double]$win.MinHeight)
        $r.MinSize = '{0}x{1}' -f [double]$win.MinWidth, [double]$win.MinHeight
        $r.At150 = & $layout 1280 672
        $r.At125 = & $layout 1536 816
        $r.AtWide = & $layout 1920 1032
        Set-MspkiGuiSnapshotLayout -Window $win -Width 1360 -Height 860; & $settle

        # ------------------------------------------------------------------ the three palettes: the lines and the bar outlines are seen
        $seen = {
            $card = $ui.QrTimelineCard.Background.Color
            $o = [ordered]@{ Line = 99.0; Edge = 99.0; Glyphs = 0; GlyphEmpty = 0; ClassWords = 0; Parts = 0 }
            foreach ($ln in @(& $all $ui.QrLines { param($v) $v -is [System.Windows.Shapes.Line] })) { $o.Line = [math]::Min($o.Line, (& $ratio $ln.Stroke.Color $card)) }
            foreach ($bd in @(& $all $ui.QrBars { param($v) $v -is [System.Windows.Controls.Border] -and [string]$v.Name -eq 'Edge' })) { $o.Edge = [math]::Min($o.Edge, (& $ratio $bd.BorderBrush.Color $card)) }
            $o.Parts = @(& $all $ui.QrBars { param($v) $v -is [System.Windows.Controls.Border] -and [string]$v.Tag -and $v.ActualWidth -gt 0.5 -and $v.Background -is [System.Windows.Media.SolidColorBrush] }).Count
            foreach ($tb in @(& $all $ui.QrBars { param($v) $v -is [System.Windows.Controls.TextBlock] -and [string]$v.FontFamily -match 'Segoe (Fluent|MDL2)' })) { $o.Glyphs++; if (-not [string]$tb.Text) { $o.GlyphEmpty++ } }
            $o.ClassWords = @($ui.QrBars.Items | Where-Object { [string]$_.ClassPill.Text }).Count
            [pscustomobject]$o
        }
        $r.SeenLight = & $seen
        $win.Resources.MergedDictionaries[0] = (Import-MspkiGuiPalette -Theme Dark); & $settle
        $r.SeenDark = & $seen
        Set-MspkiGuiPalette -Window $win -Theme HighContrast; & $settle
        $r.SeenHigh = & $seen
        $r.HighHeadline = [string]$ui.TxtQrHeadline.Text
        $r.HighBars = @(& $all $ui.QrBars { param($v) $v -is [System.Windows.Controls.Button] }).Count
        $win.Resources.MergedDictionaries[0] = (Import-MspkiGuiPalette -Theme Light); & $settle

        # ------------------------------------------------------------------ a normal user's run: partial evidence, said
        Open-MspkiGuiResultsFile -Path $user; & $settle
        $r.UserOpenedOn = [string]$ui.Tabs.SelectedItem.Name
        Select-MspkiGuiTab -Index 10; & $settle
        $r.UserPage = [string]$ui.Tabs.SelectedItem.Name
        $r.UserHeadline = [string]$ui.TxtQrHeadline.Text
        $r.UserPartial = [bool]$ui.QrPartial.IsVisible
        $r.UserPill = [bool]$ui.QrStagePill.IsVisible
        $r.UserPartialWords = & $words $ui.QrPartial
        $r.UserPillWords = & $words $ui.QrStagePill
        $r.UserStageWords = & $words $ui.QrStageCard
        $r.UserCoverageWords = & $words $ui.QrCoverageCard
        $r.UserBars = @(& $all $ui.QrBars { param($v) $v -is [System.Windows.Controls.Button] }).Count
        Select-MspkiGuiTab -Index 0; & $settle
        $r.UserOvWords = & $words $ui.OvQuantum

        # ------------------------------------------------------------------ results without the section
        Open-MspkiGuiResultsFile -Path $plain; & $settle
        $r.PlainOv = [bool]$ui.OvQuantum.IsVisible
        Select-MspkiGuiTab -Index 10; & $settle
        $r.PlainEmpty = [bool]$ui.QrEmpty.IsVisible
        $r.PlainBody = [bool]$ui.QrScroll.IsVisible
        $r.PlainTitle = [string]$ui.TxtQrEmptyTitle.Text
        $r.PlainText = [string]$ui.TxtQrEmptyText.Text
        $r.PlainCtrlF = & $key 'F' $true
        $beforePlain = & $filesOf
        $r.PlainExport = [string](Export-MspkiGuiQuantumInventory -Format Csv)
        $r.PlainNewFiles = @(& $filesOf | Where-Object { $beforePlain -notcontains $_ }).Count

        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]$r
    } | Select-Object -Last 1
}

Describe 'Quantum Readiness in the window: the way in' {
    It 'shows the stage on the Overview, and its link opens the page' {
        $script:R.OvVisible | Should -BeTrue
        $script:R.OvWords | Should -Match 'Quantum Readiness'
        $script:R.OvWords | Should -Match ('Stage {0} of 4' -f [int]$script:AdminRun.Model.Stage.Number)
        $script:R.OvWords | Should -Match 'it never changes the PKI score'
        $script:R.OvOpens | Should -Be 'TabQuantum'
        $script:R.NavSelected | Should -Be 'TabQuantum'
        $script:R.State | Should -Be 'Ready'
    }
    It 'is in the page list and in the palette, and F6 reaches its content' {
        $script:R.NavItem | Should -BeTrue
        $script:R.NavName | Should -Match 'Quantum Readiness'
        $script:R.PalettePage | Should -Be 'TabQuantum'
        $script:R.F6 | Should -BeTrue
    }
}

Describe 'Quantum Readiness in the window: the stage and the next step' {
    It 'names the stage, shows the four steps and where the PKI is' {
        $stage = $script:AdminRun.Model.Stage
        $script:R.Headline | Should -Match ('^Stage {0} of 4: {1}' -f [int]$stage.Number, [regex]::Escape([string]$stage.Name))
        $script:R.Steps | Should -Be 4
        ($script:R.StepNames -join ' ') | Should -Match 'Know:\w+ Prepare:\w+ Pilot:\w+ Transition:\w+'
        @($script:R.StepNames | Where-Object { $_ -match ':Current$' }).Count | Should -Be 1
        $script:R.StageWords | Should -Match 'You are here'
    }
    It 'explains each stage name in one line under it, at every size (D101), and cuts none of them' {
        $want = @($script:AdminRun.Model.Stages | ForEach-Object { [string]$_.Meaning })
        foreach ($size in 'AtMin', 'At150', 'At125', 'AtWide') { @($script:R.$size.Meanings) | Should -Be $want -Because $size; ($script:R.$size.Cut -join '; ') | Should -Be '' -Because $size }
    }
    It 'says which stage holds the PKI back and what is already there, as sentences of their own (D100); nothing when no stage is skipped' {
        $script:UserRun.Model.Stage.Number | Should -Be 1
        $script:R.UserStageWords | Should -Match 'Stage 2, Prepare, could not be checked in full, so the stage stays at 1'
        $script:R.UserStageWords | Should -Match 'A post-quantum pilot hierarchy is already in place'
        $script:R.StageWords | Should -Not -Match 'so the stage stays at|is already in place'
    }
    It 'gives the one next step in the engine''s own sentence' {
        $script:R.Next | Should -Be ([string]$script:AdminRun.Model.Stage.NextStep)
        $script:R.Next | Should -Not -BeNullOrEmpty
    }
    It 'says for every criterion whether it is met, in words' {
        $script:R.StageWords | Should -Match '(?<![a-z] )Met'
        $script:R.StageWords | Should -Match 'is reached because'
    }
    It 'shows no partial-evidence box when the run read everything the stage is judged on' {
        $script:R.PartialShown | Should -Be ([bool]$script:AdminRun.Model.Stage.Partial)
        $script:R.PillShown | Should -Be ([bool]$script:AdminRun.Model.Stage.Partial)
    }
}

Describe 'Quantum Readiness in the window: the timeline' {
    It 'draws one bar per CA certificate, each a button with a full spoken name' {
        $ids = @($script:AdminRun.Model.Timeline.Bars | ForEach-Object { [string]$_.Id })
        $script:R.Bars | Should -Be $ids.Count
        @($script:R.BarIds | Sort-Object) | Should -Be @($ids | Sort-Object)
        foreach ($n in $script:R.BarNames) { $n | Should -Match 'CA certificate'; $n | Should -Match 'valid until \d'; $n | Should -Match 'Post-quantum|Quantum-vulnerable|Composite|Weak today|Unknown' }
        $script:R.BarsFocusable | Should -BeTrue
        $script:R.BarsTab | Should -Be 'Once'
    }
    It 'draws the 2030 line (dashes) and the 2035 line (solid) at the end of those years, and says what they mean' {
        $script:R.Lines | Should -Be 2
        $script:R.LineDashes[0] | Should -BeGreaterThan 0
        $script:R.LineDashes[1] | Should -Be 0
        $span = ([datetime]'2041-01-01' - [datetime]'2026-01-01').TotalDays
        [math]::Abs($script:R.LineAt[0] - (([datetime]'2031-01-01' - [datetime]'2026-01-01').TotalDays / $span)) | Should -BeLessThan 0.01
        [math]::Abs($script:R.LineAt[1] - (([datetime]'2036-01-01' - [datetime]'2026-01-01').TotalDays / $span)) | Should -BeLessThan 0.01
        $script:R.Line1 | Should -Match '2030'; $script:R.Line1 | Should -Match 'deprecated'
        $script:R.Line2 | Should -Match '2035'; $script:R.Line2 | Should -Match 'disallowed'
        $script:R.TimelineWords | Should -Match 'After 2030: deprecated'
        $script:R.TimelineWords | Should -Match 'After 2035: disallowed'
        $script:R.TimelineWords | Should -Match '2026 \| 2027'
        $script:R.TimelineWords | Should -Match '2040'
    }
    It 'places every bar by the certificate''s own dates (cut at the ends of the axis)' {
        $from = [datetime]::new(2026, 1, 1, 0, 0, 0, [DateTimeKind]::Utc); $to = [datetime]::new(2041, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
        $span = ($to - $from).TotalDays
        foreach ($bar in @($script:AdminRun.Model.Timeline.Bars)) {
            $drawn = @($script:R.BarSpans | Where-Object { $_.Id -eq [string]$bar.Id })[0]
            $drawn | Should -Not -BeNullOrEmpty
            $a = ([datetime]$bar.ValidFrom).ToUniversalTime(); $b = ([datetime]$bar.ValidTo).ToUniversalTime()
            $wantFrom = [math]::Min(1.0, [math]::Max(0.0, ($a - $from).TotalDays / $span)); $wantTo = [math]::Min(1.0, [math]::Max(0.0, ($b - $from).TotalDays / $span))
            [math]::Abs($drawn.From - $wantFrom) | Should -BeLessThan 0.012 -Because ('the start of ' + [string]$bar.Name)
            [math]::Abs($drawn.To - $wantTo) | Should -BeLessThan 0.012 -Because ('the end of ' + [string]$bar.Name)
        }
    }
    It 'opens the CA certificate sheet from a bar' {
        $script:R.BarSheet | Should -BeTrue
        $script:R.BarSheetWords | Should -Match ([regex]::Escape($script:R.BarName))
    }
}

Describe 'Quantum Readiness in the window: the hierarchies' {
    It 'shows one card per hierarchy with its one fact in words' {
        $script:R.HierarchyCards | Should -Be @($script:AdminRun.Model.Hierarchies).Count
        $script:R.HierarchyWords | Should -Match 'Mixed'
        $script:R.HierarchyWords | Should -Match 'Post-quantum'
        $script:R.HierarchyWords | Should -Match 'Weakest link'
    }
    It 'shows the chain as chips, each a button that opens the CA certificate sheet' {
        $want = 0; foreach ($h in @($script:AdminRun.Model.Hierarchies)) { $want += @($h.Chain).Count }
        $script:R.Chips | Should -Be $want
        foreach ($n in $script:R.ChipNames) { $n | Should -Match 'ML-DSA|RSA'; $n | Should -Match 'Post-quantum|Quantum-vulnerable|Composite|Weak today|Unknown' }
        $script:R.ChipSheet | Should -BeTrue
    }
}

Describe 'Quantum Readiness in the window: the inventory' {
    It 'lists every certificate and CRL of the run, and says how many' {
        $total = @($script:AdminRun.Model.Inventory.Rows).Count
        $script:R.Rows | Should -Be $total
        $script:R.ShowingAll | Should -Match ('^{0} items?$' -f $total)
        $script:R.RowSay | Should -Match 'Post-quantum|Quantum-vulnerable|Composite|Weak today|Unknown'
    }
    It 'is one Tab stop' {
        $script:R.GridTab | Should -Be 'Once'
    }
    It 'filters by class, and says how many of the whole are on show' {
        $script:R.Classes[0] | Should -Be 'All classes'
        $script:R.Classes.Count | Should -BeGreaterThan 1
        $script:R.ClassRows | Should -BeGreaterThan 0
        $script:R.ClassRows | Should -BeLessThan $script:R.Rows
        $script:R.ClassOthers | Should -Be 0
        $script:R.ShowingSome | Should -Match ('^Showing {0} of {1} items$' -f $script:R.ClassRows, $script:R.Rows)
        $script:R.ClearOn | Should -BeTrue
    }
    It 'says when nothing matches, and one button brings everything back' {
        $script:R.NoMatch | Should -BeTrue
        $script:R.NoMatchText | Should -Be 'No item matches the search and the filters.'
        $script:R.AfterClear | Should -Be ('{0}||0' -f $script:R.Rows)
    }
    It 'searches with Ctrl+F and clears with Esc' {
        $script:R.CtrlFUsed | Should -BeTrue
        $script:R.CtrlF | Should -BeTrue
        $script:R.SearchRows | Should -BeGreaterThan 0
        $script:R.SearchRows | Should -BeLessThan $script:R.Rows
        $script:R.EscText | Should -Be ''
    }
    It 'sorts from the keyboard: the Sort by box and the order button' {
        $script:R.SortStart | Should -Be 'ClassOrder/False'
        $script:R.SortChoices.Count | Should -Be 9
        $script:R.SortControlsTab | Should -BeTrue
        $script:R.SortBox | Should -Be 'ValidTo/False'
        $script:R.SortBoxOrdered | Should -BeTrue
        $script:R.SortDown | Should -Be 'ValidTo/True'
        $script:R.SortDownOrdered | Should -BeTrue
        $script:R.SortDirText | Should -Be 'Descending'
        $script:R.SortArrow | Should -Be 'Descending'
    }
    It 'sorts by a column heading too, and the Sort by box follows' {
        $script:R.HeadSort | Should -Be 'Name/False/0'
        $script:R.HeadOrdered | Should -BeTrue
        $script:R.HeadSortAgain | Should -Be 'Name/True'
    }
    It 'opens the CA certificate sheet with Enter on a CA certificate, and does nothing on a CRL' {
        $script:R.CaRows | Should -BeGreaterThan 0
        $script:R.EnterCa | Should -BeTrue
        $script:R.EnterCrl | Should -BeFalse
    }
    It 'needs no sideways scrolling' {
        $script:R.GridScrollsSideways | Should -BeFalse
    }
}

Describe 'Quantum Readiness in the window: the exports' {
    It 'writes the CSV and the JSON into the run''s own folder, and nowhere else' {
        $script:R.ExportButtons | Should -BeTrue
        @($script:R.NewFiles).Count | Should -Be 2
        foreach ($f in $script:R.NewFiles) { (Split-Path -Parent $f) | Should -Be $script:AdminRun.Folder }
        (Split-Path -Leaf $script:R.CsvPath) | Should -Match '^QuantumInventory-\d{8}-\d{6}\.csv$'
        (Split-Path -Leaf $script:R.JsonPath) | Should -Match '^QuantumInventory-\d{8}-\d{6}\.json$'
        @($script:R.Messages).Count | Should -Be 0
    }
    It 'writes the engine''s own CSV: one row per item, a byte-order mark for Excel' {
        $script:R.CsvBom | Should -Be 'EFBBBF'
        $script:R.CsvText.TrimStart([char]0xFEFF) | Should -Be $script:R.EngineCsv
        @($script:R.CsvText -split "`r?`n" | Where-Object { $_ }).Count | Should -Be ($script:R.Rows + 1)
    }
    It 'writes JSON that reads back, with the stage and every row' {
        $doc = $script:R.JsonText | ConvertFrom-Json
        $doc | Should -Not -BeNullOrEmpty
        $script:R.JsonText | Should -Match '"Stage"'
        ([regex]::Matches($script:R.JsonText, '"SignatureAlgorithm"')).Count | Should -BeGreaterOrEqual $script:R.Rows
    }
}

Describe 'Quantum Readiness in the window: plan and learning cards' {
    It 'shows one plan card per Quantum Readiness finding, with what was found, why it matters and what to plan' {
        $script:R.PlanCards | Should -Be @($script:AdminRun.Model.Cards).Count
        $script:R.PlanCards | Should -BeGreaterThan 0
        foreach ($id in $script:R.PlanIds) { $id | Should -Match '^PQ-\d\d$' }
        $script:R.PlanWords | Should -Match 'What was found'
        $script:R.PlanWords | Should -Match 'Why it matters'
        $script:R.PlanWords | Should -Match 'What to plan'
    }
    It 'opens the card''s finding, and copies a source''s address (the window opens no browser)' {
        $script:R.PlanFindButtons | Should -Be $script:R.PlanCards
        $script:R.Asked | Should -Be $script:R.AskedWanted
        $script:R.Asked | Should -Not -BeNullOrEmpty
        $script:R.PlanSources | Should -BeGreaterThan 0
        $script:R.Copied | Should -Be $script:R.CopiedWanted
        $script:R.SourceName | Should -Match 'copy'
    }
    It 'shows the learning cards with their sources' {
        $script:R.LearnCards | Should -Be @($script:AdminRun.Model.LearningCards).Count
        $script:R.LearnCards | Should -BeGreaterThan 0
        $script:R.LearnSources | Should -BeGreaterThan 0
        $script:R.LearnNotAddress | Should -Be 0
        $script:R.LearnWords | Should -Match 'Sources'
    }
    It 'explains the classes in words and says what the run read' {
        $script:R.ClassRowsShown | Should -Be @($script:AdminRun.Model.Classes).Count
        $script:R.CoverageWords | Should -Match 'Post-quantum'
        $script:R.CoverageWords | Should -Match 'Quantum-vulnerable'
        $script:R.CoverageWords | Should -Match 'What this run read'
        $script:R.CoverageWords | Should -Match 'never changes the PKI score'
    }
    It 'has no button that copies, saves or runs a script (D53)' {
        $script:R.ScriptButtons | Should -Be 0
    }
}

Describe 'Quantum Readiness in the window: sizes' {
    It 'fits the minimum window: nothing outside the page, nothing cut, no sideways scrolling, the page scrolls' {
        $script:R.MinSize | Should -Match '^\d+x(5\d\d|600)$'
        $at = $script:R.AtMin
        $at.PageSideways | Should -BeFalse; $at.GridSideways | Should -BeFalse; $at.PageScrolls | Should -BeTrue
        ($at.Outside -join '; ') | Should -Be ''
        ($at.Cut -join '; ') | Should -Be ''
        $at.CardColumns | Should -Be 2
        $at.Columns | Should -Not -Contain 'Touchpoint'; $at.Columns | Should -Not -Contain 'Hierarchy'
        $at.Columns | Should -Contain 'ClassOrder'; $at.Columns | Should -Contain 'ValidTo'; $at.Columns | Should -Contain 'AfterText'
        $at.NameWidth | Should -BeGreaterOrEqual 170
        # The post-quantum key text is long, so the Item column gives way; the name cell then says what kind of item each row is.
        $at.Columns | Should -Not -Contain 'ItemText'
        $at.GridRows | Should -BeGreaterThan 0
        $at.Kinds | Should -Be $at.GridRows
        $at.KindsUnder | Should -Be $at.GridRows
        $at.AxisWidth | Should -BeGreaterThan 300
        $at.Steps | Should -Be 4
    }
    It 'fits a 1920x1080 screen at 150 % with the taskbar (1280x672)' {
        $at = $script:R.At150
        $at.PageSideways | Should -BeFalse; $at.GridSideways | Should -BeFalse
        ($at.Outside -join '; ') | Should -Be ''
        ($at.Cut -join '; ') | Should -Be ''
        $at.NameWidth | Should -BeGreaterOrEqual 170
        $at.Columns | Should -Contain 'KeyText'; $at.Columns | Should -Contain 'SignatureText'
    }
    It 'fits a 1920x1080 screen at 125 % with the taskbar (1536x816)' {
        $at = $script:R.At125
        $at.PageSideways | Should -BeFalse; $at.GridSideways | Should -BeFalse
        ($at.Outside -join '; ') | Should -Be ''
        ($at.Cut -join '; ') | Should -Be ''
        $at.CardColumns | Should -Be 2
        $at.Columns | Should -Contain 'ItemText'; $at.NameWidth | Should -BeGreaterOrEqual 170
    }
    It 'shows every column on a wide window' {
        $at = $script:R.AtWide
        $at.Columns.Count | Should -Be 9
        $at.Kinds | Should -Be 0
        $at.GridSideways | Should -BeFalse
        ($at.Outside -join '; ') | Should -Be ''
        ($at.Cut -join '; ') | Should -Be ''
    }
}

Describe 'Quantum Readiness in the window: colour never carries the meaning alone' {
    It 'keeps the two lines and every bar''s outline visible in the <_> palette (3:1 or more), with an icon and a word per class' -ForEach 'Light', 'Dark', 'High' {
        $seen = $script:R.('Seen' + $_)
        $seen.Line | Should -BeGreaterOrEqual 3.0
        $seen.Edge | Should -BeGreaterOrEqual 3.0
        $seen.Glyphs | Should -BeGreaterOrEqual $script:R.Bars
        $seen.GlyphEmpty | Should -Be 0
        $seen.ClassWords | Should -Be $script:R.Bars
        $seen.Parts | Should -BeGreaterOrEqual $script:R.Bars
    }
    It 'shows the same page in high contrast' {
        $script:R.HighHeadline | Should -Be $script:R.Headline
        $script:R.HighBars | Should -Be $script:R.Bars
    }
}

Describe 'Quantum Readiness in the window: partial evidence and missing data, said plainly' {
    It 'follows the results on show (another results file opens on the Overview; the page then shows that run)' {
        $script:R.UserOpenedOn | Should -Be 'TabSummary'
        $script:R.UserPage | Should -Be 'TabQuantum'
        $script:R.UserBars | Should -Be @($script:UserRun.Model.Timeline.Bars).Count
    }
    It 'marks a stage judged on partial evidence, and names what was not read and the exact right' {
        [bool]$script:UserRun.Model.Stage.Partial | Should -BeTrue
        $script:R.UserHeadline | Should -Match '\(partial\)$'
        $script:R.UserPill | Should -BeTrue
        $script:R.UserPillWords | Should -Match 'Partial evidence'
        $script:R.UserPartial | Should -BeTrue
        $script:R.UserPartialWords | Should -Match 'Partial: this run could not read everything'
        $script:R.UserPartialWords | Should -Match 'local Administrators on ca01\.corp\.example\.test'
        $script:R.UserPartialWords | Should -Match 'local Administrators on pqc-sub01\.corp\.example\.test'
        $script:R.UserStageWords | Should -Match 'Partial: this run could not read everything the stage is judged on'
    }
    It 'says in the coverage what needs rights, and on the Overview that the stage is partial' {
        $script:R.UserCoverageWords | Should -Match 'Needs rights'
        $script:R.UserOvWords | Should -Match 'partial'
    }
    It 'says plainly when the results have no Quantum Readiness section, and exports nothing' {
        $script:R.PlainOv | Should -BeFalse
        $script:R.PlainEmpty | Should -BeTrue
        $script:R.PlainBody | Should -BeFalse
        $script:R.PlainTitle | Should -Be 'These results have no Quantum Readiness section'
        $script:R.PlainText | Should -Match 'Run the check now'
        $script:R.PlainCtrlF | Should -BeTrue
        $script:R.PlainExport | Should -Be ''
        $script:R.PlainNewFiles | Should -Be 0
    }
}
