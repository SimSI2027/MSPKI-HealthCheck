# GUI-2 Part C in the real window: the hierarchy's "At a glance" cards (only when they fit), a CA of the hierarchy on the Discovery map
# (the pane's link and the M key), the issued tile that is the filter on show, PKI services in two columns on a wide window, the palette
# ranking the page's own entries first, and the 50 ms rule for each of these changes. Runs are written to TestDrive only, from the
# example.test fixture (example names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $folder = Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 100
    $script:Run = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($script:Run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    $script:OutRoot = Join-Path $TestDrive 'out'

    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($folder, $module, $outRoot, $run)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param($Text, $Title, $Icon) Write-Output ('MESSAGEBOX: ' + $Text) }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $run
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1920; $win.Height = 1080; $win.Show(); [void]$win.Activate()
            $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
            & $settle
            $r = [ordered]@{}
            $peerOf = { param($el) [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($el) }
            $invoke = { param($b) if ($null -eq $b) { return }; (& $peerOf $b).GetPattern([System.Windows.Automation.Peers.PatternInterface]::Invoke).Invoke(); Wait-MspkiGuiIdle -Rounds 3 }
            $buttons = {
                param($root)
                $list = New-Object System.Collections.ArrayList; $st = New-Object System.Collections.Stack; $st.Push($root)
                while ($st.Count -gt 0) {
                    $e = $st.Pop()
                    if ($e -is [System.Windows.UIElement] -and -not $e.IsVisible) { continue }
                    if ($e -is [System.Windows.Controls.Button]) { [void]$list.Add($e) }
                    if ($e -is [System.Windows.Media.Visual]) { for ($i = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e) - 1; $i -ge 0; $i--) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } }
                }
                $list.ToArray()
            }
            $median = { param([scriptblock]$what) $t = @(foreach ($i in 1..5) { $sw = [System.Diagnostics.Stopwatch]::StartNew(); & $what; $sw.Elapsed.TotalMilliseconds }); [math]::Round(@($t | Sort-Object)[2], 1) }

            # --- the Overview: the CA cards say the time left as the hierarchy does; the limits of the run are short lines ------------------
            $r.CardPills = (@($ui.CaList.Items | ForEach-Object { [string]$_.ExpiryPill.Text }) -join '|')
            # (GUI-7 W-06: the limits are a heading and a list now.)
            $r.Limits = $(if ($ui.PanelLimits.IsVisible) { [string]$ui.TxtLimitsHead.Text + [Environment]::NewLine + (@($ui.LimitsList.ItemsSource) -join [Environment]::NewLine) } else { '' }); $r.LimitsMax = [double]$ui.PanelLimits.MaxWidth
            # --- CAs and templates, Hierarchy, 1920 x 1080 ----------------------------------------------------------------------------------
            [void](Invoke-MspkiGuiShortcut -Key 'D3' -Ctrl $true -Alt $false -Shift $false); & $settle
            $r.GlanceWide = [bool]$ui.PkiGlance.IsVisible
            $gb = @(& $buttons $ui.PkiGlanceList)
            $r.GlanceNames = (@($gb | ForEach-Object { [string](& $peerOf $_).GetName() }) -join ' | ')
            $r.GlanceTags = (@($gb | ForEach-Object { [string]$_.Tag }) -join ',')
            $r.Rows = @($ui.PkiHierList.Items).Count
            $r.ListBottom = [math]::Round($ui.PkiHierList.TranslatePoint((New-Object System.Windows.Point(0, $ui.PkiHierList.ActualHeight)), $ui.PkiHierPanel).Y, 0)
            $r.GlanceTop = [math]::Round($ui.PkiGlance.TranslatePoint((New-Object System.Windows.Point(0, 0)), $ui.PkiHierPanel).Y, 0)
            # Every row is still on screen above the cards (no scroll bar took their place).
            $sv = Find-MspkiGuiSnapshotVisual -Root $ui.PkiHierList -Test { param($v) $v -is [System.Windows.Controls.ScrollViewer] }
            $r.ListScrolls = [bool]($null -ne $sv -and $sv.ScrollableHeight -gt 0)
            # "Runs out first" selects the CA it names; "Templates" opens the Templates view.
            $firstTag = [string]$gb[0].Tag
            $ui.PkiHierList.SelectedIndex = 0; & $settle
            & $invoke $gb[0]; & $settle
            $r.GlanceSelects = ([string]$ui.PkiHierList.SelectedItem.Tag -eq $firstTag)
            & $invoke $gb[3]; & $settle
            $r.GlanceOpensTemplates = [bool]$ui.RbPkiTpl.IsChecked
            $ui.RbPkiHier.IsChecked = $true; & $settle
            # --- a CA of the hierarchy on the map: the link of the pane, then the M key --------------------------------------------------------
            $row = @($ui.PkiHierList.Items | Where-Object { $_.Enterprise })[0]
            $ui.PkiHierList.SelectedItem = $row; & $settle
            $pane = $ui.PkiHost.Content
            $r.PaneMapTag = [string]$pane.MapTag
            $link = @(@(& $buttons $ui.PkiHost) | Where-Object { ([string]$_.Tag).StartsWith('pkimap:') })[0]
            $r.LinkName = $(if ($null -ne $link) { [string](& $peerOf $link).GetName() } else { '' })
            # The step itself, timed on the window's thread (the first time the map page is shown in this window, then once more).
            $sw = [System.Diagnostics.Stopwatch]::StartNew(); Invoke-MspkiGuiPkiPaneCommand -Tag ([string]$pane.MapTag); $r.MapFirstMs = [math]::Round($sw.Elapsed.TotalMilliseconds, 1); & $settle
            $r.FirstOpensMap = ([string]$ui.Tabs.SelectedItem.Name -eq 'TabMap')
            . (Join-Path $folder '..\..\tests\TestTiming.ps1')
            # FIX-14: the median of five after a warm-up, coming back to the hierarchy before each.
            $r.MapLinkMs = [math]::Round((Measure-TestMedianOfFive {
                        [void](Invoke-MspkiGuiShortcut -Key 'D3' -Ctrl $true -Alt $false -Shift $false); [void](& $settle)
                        $sw = [System.Diagnostics.Stopwatch]::StartNew(); [void](Invoke-MspkiGuiPkiPaneCommand -Tag ([string]$pane.MapTag)); $linkMs = $sw.Elapsed.TotalMilliseconds
                        [void](& $settle)
                        $linkMs
                    }), 1)
            [void](Invoke-MspkiGuiShortcut -Key 'D3' -Ctrl $true -Alt $false -Shift $false); & $settle
            $link = @(@(& $buttons $ui.PkiHost) | Where-Object { ([string]$_.Tag).StartsWith('pkimap:') })[0]
            & $invoke $link; & $settle
            $r.LinkOpensMap = ([string]$ui.Tabs.SelectedItem.Name -eq 'TabMap')
            $r.MapSelected = [string]$g.MapSelectedEntity
            $r.MapPaneKind = $(if ($null -ne $ui.MapHost.Content) { [string]$ui.MapHost.Content.Kind } else { '' })
            [void](Invoke-MspkiGuiShortcut -Key 'D3' -Ctrl $true -Alt $false -Shift $false); & $settle
            $row2 = @($ui.PkiHierList.Items | Where-Object { $_.Enterprise })[-1]
            $ui.PkiHierList.SelectedItem = $row2; & $settle
            $want2 = ([string]$ui.PkiHost.Content.MapTag).Substring(7)
            $r.MapKeyMs = [math]::Round((Measure-TestMedianOfFive {
                        param($run)
                        if ($run -gt 0) { [void](Invoke-MspkiGuiShortcut -Key 'D3' -Ctrl $true -Alt $false -Shift $false); [void](& $settle) }
                        [void]$ui.PkiHierList.Focus(); [void](Wait-MspkiGuiIdle -Rounds 2)
                        $src = [System.Windows.PresentationSource]::FromVisual($win)
                        $target = [System.Windows.Input.Keyboard]::FocusedElement; if ($null -eq $target) { $target = $ui.PkiHierList }
                        $ke = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $src, 0, [System.Windows.Input.Key]::M)
                        $ke.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
                        $sw = [System.Diagnostics.Stopwatch]::StartNew(); $target.RaiseEvent($ke); $keyMs = $sw.Elapsed.TotalMilliseconds
                        $r.KeyHandled = [bool]$ke.Handled
                        [void](& $settle)
                        $keyMs
                    }), 1)
            $r.KeyOpensMap = ([string]$ui.Tabs.SelectedItem.Name -eq 'TabMap')
            $r.KeySelected = ([string]$g.MapSelectedEntity -eq $want2)
            # --- the issued tiles: the one on show is marked and says "Selected" -----------------------------------------------------------
            [void](Invoke-MspkiGuiShortcut -Key 'D3' -Ctrl $true -Alt $false -Shift $false); $ui.RbPkiIssued.IsChecked = $true; & $settle
            $tiles = @(& $buttons $ui.PkiTileList)
            $status = { (@($tiles | Where-Object { [System.Windows.Automation.AutomationProperties]::GetItemStatus($_) -eq 'Selected' } | ForEach-Object { [string]$_.Tag }) -join ',') }
            $r.TileLabels = (@($ui.PkiTileList.Items | ForEach-Object { [string]$_.Label }) -join ',')
            $r.TileFirst = & $status
            $t60 = @($tiles | Where-Object { [string]$_.Tag -eq 'q:exp60' })[0]
            & $invoke $t60; & $settle
            $r.TileAfter = & $status
            $r.TileItemStatus = [string](& $peerOf $t60).GetItemStatus()
            $r.TileKeepsFocusable = [bool]$t60.IsVisible
            $r.TileMarkMs = & $median { Update-MspkiGuiPkiTileMark }
            Clear-MspkiGuiPkiIssuedFilter; & $settle
            $r.TileCleared = & $status
            # --- PKI services: two columns at this width, one when the window is narrow ------------------------------------------------------
            [void](Invoke-MspkiGuiShortcut -Key 'D7' -Ctrl $true -Alt $false -Shift $false); & $settle
            $r.SvcTotal = @($g.SvcCards).Count
            $r.SvcWideColumns = [int]$g.SvcColumns
            $r.SvcWideLeft = @($ui.SvcList.Items).Count; $r.SvcWideRight = @($ui.SvcList2.Items).Count
            $r.SvcRightVisible = [bool]$ui.SvcList2.IsVisible
            $r.SvcOrder = ((@($ui.SvcList.Items) + @($ui.SvcList2.Items) | ForEach-Object { [string]$_.Title }) -join '|') -eq ((@($g.SvcCards) | ForEach-Object { [string]$_.Title }) -join '|')
            $r.SvcRightX = $(if ($ui.SvcList2.IsVisible) { [math]::Round($ui.SvcList2.TranslatePoint((New-Object System.Windows.Point(0, 0)), $ui.SvcScroll).X, 0) } else { -1 })
            $r.SvcLeftWidth = [math]::Round($ui.SvcList.ActualWidth, 0)
            $r.SvcNames = (@($ui.SvcList, $ui.SvcList2 | ForEach-Object { [string][System.Windows.Automation.AutomationProperties]::GetName($_) }) -join ' | ')
            # A card of the second column opens its service in the pane.
            $b2 = @(@(& $buttons $ui.SvcList2) | Where-Object { [string]$_.Tag })[0]
            if ($null -ne $b2) { $before = $ui.SvcHost.Content; & $invoke $b2; & $settle; $r.SvcSecondOpens = ($null -ne $ui.SvcHost.Content -and [string]$ui.SvcHost.Content.Kind -ne 'None') } else { $r.SvcSecondOpens = $true }
            $r.SvcSwitchMs = & $median { Set-MspkiGuiServiceColumn -Force; $ui.SvcScroll.UpdateLayout() }
            # --- the palette on the page it was opened on ------------------------------------------------------------------------------------
            $caName = [string]$row.Name
            $first = {
                param([string]$tab, [string]$query)
                $ui.Tabs.SelectedItem = $ui[$tab]; & $settle
                Open-MspkiGuiPalette; Wait-MspkiGuiIdle -Rounds 2
                $ui.PaletteText.Text = $query; Wait-MspkiGuiIdle -Rounds 3
                $a = $(if (@($ui.PaletteList.Items).Count -gt 0) { [string]@($ui.PaletteList.Items)[0].Action } else { '' })
                Close-MspkiGuiPalette; Wait-MspkiGuiIdle -Rounds 2
                $a
            }
            $r.PalPkiEmpty = & $first 'TabPki' ''
            $r.PalSummaryEmpty = & $first 'TabSummary' ''
            $r.PalPki = & $first 'TabPki' $caName
            $r.PalObjects = & $first 'TabObjects' $caName
            $r.PalMap = & $first 'TabMap' $caName
            $r.PalRun = & $first 'TabPki' 'run'
            # --- the minimum size: no cards under the rows, one column of services ---------------------------------------------------------
            $win.Width = 1080; $win.Height = 700; & $settle
            [void](Invoke-MspkiGuiShortcut -Key 'D3' -Ctrl $true -Alt $false -Shift $false); $ui.RbPkiHier.IsChecked = $true; & $settle
            $r.GlanceMin = [bool]$ui.PkiGlance.IsVisible
            $ui.RbPkiIssued.IsChecked = $true; & $settle
            # No tile label is cut at the minimum size (one label at every width).
            $cut = New-Object System.Collections.ArrayList
            foreach ($b in @(& $buttons $ui.PkiTileList)) {
                $tb = Find-MspkiGuiSnapshotVisual -Root $b -Test { param($v) $v -is [System.Windows.Controls.TextBlock] -and [string]$v.Text -and [double]$v.FontSize -eq 11 }
                if ($null -eq $tb) { continue }
                $tb.Measure((New-Object System.Windows.Size([double]::PositiveInfinity, [double]::PositiveInfinity)))
                if ($tb.DesiredSize.Width -gt $tb.ActualWidth + 0.5) { [void]$cut.Add(('{0} ({1:N0} of {2:N0})' -f $tb.Text, $tb.ActualWidth, $tb.DesiredSize.Width)) }
            }
            $r.TileCut = ($cut -join ', ')
            [void](Invoke-MspkiGuiShortcut -Key 'D7' -Ctrl $true -Alt $false -Shift $false); & $settle
            $r.SvcMinColumns = [int]$g.SvcColumns; $r.SvcMinLeft = @($ui.SvcList.Items).Count; $r.SvcMinRightVisible = [bool]$ui.SvcList2.IsVisible
            $win.Close()
            [pscustomobject]$r
        }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument($script:OutRoot).AddArgument($script:Run)
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:W = @($out | Where-Object { $_ -isnot [string] })[-1]
    $script:Msg = @($out | Where-Object { $_ -is [string] })
    $script:W | Format-List | Out-String -Width 400 | Write-Host
}

Describe 'C2: the hierarchy on a wide screen with a small estate' {
    It 'opened without a Windows message box' { $script:Msg.Count | Should -Be 0 }
    It 'shows four cards under the rows at 1920 x 1080, each with a plain-language name, and never in a row''s place' {
        $script:W.GlanceWide | Should -BeTrue
        $script:W.GlanceNames | Should -BeLike 'Runs out first: * | Need attention: * | CRLs: * | Templates: *'
        $script:W.GlanceTags | Should -Match '^pkica:.*,pkica:.*,pkica:.*,pkiview:Templates$'
        $script:W.ListScrolls | Should -BeFalse
        $script:W.GlanceTop | Should -BeGreaterOrEqual $script:W.ListBottom
    }
    It 'selects the CA a card names and opens the view a card counts' {
        $script:W.GlanceSelects | Should -BeTrue
        $script:W.GlanceOpensTemplates | Should -BeTrue
    }
    It 'shows no cards at the minimum size (the rows need the room)' { $script:W.GlanceMin | Should -BeFalse }
}

Describe 'C4: a CA of the hierarchy on the Discovery map' {
    It 'has the link "Show on the map" in the CA''s pane, named for a screen reader, and it opens the map on that CA' {
        $script:W.PaneMapTag | Should -BeLike 'pkimap:*'
        $script:W.LinkName | Should -Be 'Show this CA on the Discovery map'
        $script:W.LinkOpensMap | Should -BeTrue
        $script:W.MapSelected | Should -Be $script:W.PaneMapTag.Substring(7)
        $script:W.MapPaneKind | Should -Be 'Entity'
    }
    It 'does the same with M on a row of the hierarchy' {
        $script:W.KeyHandled | Should -BeTrue
        $script:W.KeyOpensMap | Should -BeTrue
        $script:W.KeySelected | Should -BeTrue
    }
    It 'takes one short step of the window''s thread (the 50 ms rule)' -Tag 'Perf' {
        ('Hierarchy to map: first time {0} ms (the map page is shown for the first time), then {1} ms by the link and {2} ms by the M key (the page comes on show; the CA is selected in a step of its own); tile mark {3} ms; service columns {4} ms' -f $script:W.MapFirstMs, $script:W.MapLinkMs, $script:W.MapKeyMs, $script:W.TileMarkMs, $script:W.SvcSwitchMs) | Write-Host
        $script:W.FirstOpensMap | Should -BeTrue
        [double]$script:W.MapLinkMs | Should -BeLessThan (Get-TestPerfBudget 50)
        [double]$script:W.MapKeyMs | Should -BeLessThan (Get-TestPerfBudget 50)
    }
}

Describe 'C3 (D19): the issued tile that is the filter on show' {
    It 'keeps one label at every width and cuts none at the minimum size' {
        $script:W.TileLabels | Should -Be 'All,Next 30 days,Next 60 days,Next 90 days,On no CA,Revoked,Expired'
        $script:W.TileCut | Should -BeNullOrEmpty
    }
    It 'marks "All" at first, the tile that was chosen after that, and "All" again when the filters are cleared' {
        $script:W.TileFirst | Should -Be 'q:all'
        $script:W.TileAfter | Should -Be 'q:exp60'
        $script:W.TileItemStatus | Should -Be 'Selected'
        $script:W.TileCleared | Should -Be 'q:all'
    }
    It 'marks it in one short step (the 50 ms rule)' -Tag 'Perf' { [double]$script:W.TileMarkMs | Should -BeLessThan (Get-TestPerfBudget 50) }
}

Describe 'C2: PKI services on a wide screen' {
    It 'lays the cards out in two columns at 1920 x 1080, in reading order, side by side' {
        $script:W.SvcWideColumns | Should -Be 2
        $script:W.SvcRightVisible | Should -BeTrue
        ($script:W.SvcWideLeft + $script:W.SvcWideRight) | Should -Be $script:W.SvcTotal
        $script:W.SvcWideLeft | Should -BeGreaterThan 0; $script:W.SvcWideRight | Should -BeGreaterThan 0
        $script:W.SvcOrder | Should -BeTrue
        $script:W.SvcRightX | Should -BeGreaterOrEqual ($script:W.SvcLeftWidth + 16)
        $script:W.SvcNames | Should -Be 'PKI services | PKI services, second column'
    }
    It 'opens a service from a card of the second column' { $script:W.SvcSecondOpens | Should -BeTrue }
    It 'keeps one column at the minimum size' {
        $script:W.SvcMinColumns | Should -Be 1
        $script:W.SvcMinLeft | Should -Be $script:W.SvcTotal
        $script:W.SvcMinRightVisible | Should -BeFalse
    }
    It 'changes between one column and two in one short step (the 50 ms rule)' -Tag 'Perf' { [double]$script:W.SvcSwitchMs | Should -BeLessThan (Get-TestPerfBudget 50) }
}

Describe 'C4: the palette on the page it was opened on' {
    It 'opens with the page''s own commands on CAs and templates, and with Run on the Overview' {
        $script:W.PalPkiEmpty | Should -Be 'cmd:pkihier'
        $script:W.PalSummaryEmpty | Should -Be 'cmd:run'
    }
    It 'offers the CA''s own entry first on CAs and templates, and the object first on Objects and on the map' {
        $script:W.PalPki | Should -BeLike 'pki:ca:*'
        $script:W.PalObjects | Should -BeLike 'ent:*'
        $script:W.PalMap | Should -BeLike 'ent:*'
    }
    It 'still offers the best match first ("run" is the run, on any page)' { $script:W.PalRun | Should -Be 'cmd:run' }
}

Describe 'C3 (D26, O5): the Overview' {
    It 'says the time a CA certificate has left in the words of the hierarchy' {
        $script:W.CardPills | Should -Not -BeNullOrEmpty
        $script:W.CardPills | Should -Not -Match '\d{3,} days'
    }
    It 'lists the limits of the run as lines of their own in a readable measure' {
        if ($script:W.Limits) { $script:W.Limits | Should -BeLike ("Limits of this run" + [Environment]::NewLine + '*') }
        $script:W.LimitsMax | Should -BeLessOrEqual 920
    }
}
