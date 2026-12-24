# GUI-1: the "CAs and templates" page in the real window (src/Gui/GuiPkiPage.ps1, MainWindow.xaml): reachable by keyboard alone, read by UI
# Automation, the shortcut scheme by navigation order, the panes, the exports, every "no rows" state of the issued certificates, and the
# 50 ms rule measured with 500 templates x 20 CAs and 50,000 issued rows. Before GUI-1 the window had no such page. Runs are written to
# TestDrive only, from the example.test fixture extended by the developer sample core (example names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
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
            if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}: {2}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber, ([string]$_.InvocationInfo.Line).Trim() }) -join '; ') }
            return $out
        }
        finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    }
    $script:OutRoot = Join-Path $TestDrive 'out'
    $script:NewRun = {
        param([string]$Name, [hashtable]$Options = @{})
        $folder = Join-Path $script:OutRoot $Name
        [void][System.IO.Directory]::CreateDirectory($folder)
        $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
        $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder @Options
        $p = Join-Path $folder 'results.json'
        [System.IO.File]::WriteAllText($p, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
        return $p
    }
    $script:RunEstate = & $script:NewRun 'estate' @{ IssuedRows = 400 }
    $script:RunBig = & $script:NewRun 'big' @{ ExtraTemplates = 490; ExtraCas = 17; IssuedState = 'NotRequested' }
    $script:RunNotAsked = & $script:NewRun 'notasked' @{ IssuedState = 'NotRequested' }
    $script:RunMissing = & $script:NewRun 'missing' @{ IssuedState = 'ComponentMissing' }
    $script:RunDenied = & $script:NewRun 'denied' @{ IssuedState = 'Denied' }
    # 50,000 rows: the capped sample, with its rows file replaced by a generated one of the full size (written directly: the product's CSV
    # writer is not what is measured here).
    $script:RunLarge = & $script:NewRun 'large' @{ IssuedState = 'Capped'; IssuedRows = 200 }
    $largeFolder = Split-Path -Parent $script:RunLarge
    $ld = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText($script:RunLarge, [System.Text.Encoding]::UTF8))
    foreach ($ca in @($ld.Inventory.IssuedCertificates.CAs)) {
        if ([string]$ca.CA -eq 'Example-Sub-CA2') { $ca.Rows = 50000; $ca.Summary.Total = 50000; $ca.Summary.Issued = 49000; $ca.Summary.Revoked = 1000 }
        else { $ca.Status = 'PermissionDenied'; $ca.Rows = 0; $ca.Summary = $null }
    }
    $ld.Inventory.IssuedCertificates.MaxRows = 50000
    [System.IO.File]::WriteAllText($script:RunLarge, ($ld | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    $w = New-Object System.IO.StreamWriter((Join-Path $largeFolder 'issued-certificates.csv'), $false, (New-Object System.Text.UTF8Encoding($true)))
    try {
        $w.WriteLine('"CA","Request id","Template","Requester","Common name","Valid from","Valid to","Serial number","Status"')
        $tpl = @('Example-TLSWebServer', 'Example-ComputerAuth', 'Example-UserAuth', 'User', 'Machine', 'WebServer')
        $start = [DateTime]::new(2025, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
        for ($i = 1; $i -le 50000; $i++) {
            $from = $start.AddMinutes($i * 19)
            $w.WriteLine(('"Example-Sub-CA2","{0}","{1}","CORP\device{2:0000}$","device{2:0000}.corp.example.test","{3}","{4}","6100{0:X8}","{5}"' -f $i, $tpl[$i % 6], ($i % 3000), $from.ToString('yyyy-MM-ddTHH:mm:ssZ'), $from.AddDays(365).ToString('yyyy-MM-ddTHH:mm:ssZ'), $(if (($i % 50) -eq 0) { 'Revoked' } else { 'Issued' })))
        }
    }
    finally { $w.Dispose() }
    $script:R = @(Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $script:OutRoot, $script:RunEstate, $script:RunBig, $script:RunLarge, $script:RunNotAsked, $script:RunMissing, $script:RunDenied) -Script {
            param($folder, $module, $outRoot, $estate, $big, $large, $notAsked, $missing, $denied)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param($Text, $Title, $Icon) Write-Output ('MESSAGEBOX: ' + $Text) }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $estate
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
            $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
            & $settle
            $r = [ordered]@{}
            $key = { param([string]$k, [bool]$ctrl = $false) [bool](Invoke-MspkiGuiShortcut -Key $k -Ctrl $ctrl -Alt $false -Shift $false) }
            $tab = { if ($null -ne $ui.Tabs.SelectedItem) { [string]$ui.Tabs.SelectedItem.Name } else { '' } }
            $nav = { if ($null -ne $ui.NavList.SelectedItem) { [string]$ui.NavList.SelectedItem.Tag } else { '' } }
            # Real key events through the input manager (A5-28): the key travels the same route as one from the keyboard.
            # The key is raised on the element that has the keyboard focus and travels the tree as a key from the keyboard does: PreviewKeyDown
            # down from the window (where the shortcuts are), then KeyDown up from the element (where a list or a grid handles it).
            $press = {
                param([System.Windows.Input.Key]$k)
                $target = [System.Windows.Input.Keyboard]::FocusedElement
                if ($null -eq $target) { $target = $win }
                $src = [System.Windows.PresentationSource]::FromVisual($win)
                $e = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $src, 0, $k)
                $e.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
                $target.RaiseEvent($e)
                if (-not $e.Handled) { $e.RoutedEvent = [System.Windows.Input.Keyboard]::KeyDownEvent; $target.RaiseEvent($e) }
                Wait-MspkiGuiIdle -Rounds 2
            }
            $c = @{ n = 0 }
            # BUILD-4 E5: the median of 7, after one warm-up and with a full garbage collection and an idle window before each sample, so
            # that a collection of what earlier test files left (full-suite load) does not land inside one action. The budget is unchanged.
            $med = {
                param([scriptblock]$op)
                $c.n++; $sw = [Diagnostics.Stopwatch]::StartNew(); & $op; Wait-MspkiGuiIdle -Rounds 1
                $v = @(foreach ($i in 1..7) { [GC]::Collect(); [GC]::WaitForPendingFinalizers(); Wait-MspkiGuiIdle -Rounds 1; $c.n++; $sw = [Diagnostics.Stopwatch]::StartNew(); & $op; $sw.Elapsed.TotalMilliseconds })
                [math]::Round(@($v | Sort-Object)[3], 1)
            }
            $peerTexts = {
                param($root)
                $names = New-Object System.Collections.ArrayList
                $walk = New-Object System.Collections.Stack; $walk.Push($root)
                while ($walk.Count -gt 0) { $p = $walk.Pop(); $nm = [string]$p.GetName(); if ($nm) { [void]$names.Add($nm) }; $kids = $p.GetChildren(); if ($null -ne $kids) { foreach ($k in $kids) { $walk.Push($k) } } }
                return $names.ToArray()
            }

            # --- Navigation and shortcuts: Ctrl+1..9 follow the navigation pane; Learn is F1; the number pad works -------------------------
            $r.NavOrder = (@($ui.NavList.Items | ForEach-Object { [string]$_.Tag }) -join ',')
            $r.NavTips = (@($ui.NavList.Items | ForEach-Object { [string]$_.ToolTip }) -join '|')
            $r.StartTab = (& $tab); $r.StartNav = (& $nav)
            $seq = New-Object System.Collections.ArrayList
            foreach ($n in 1..9) { [void](& $key ('D{0}' -f $n) $true); Wait-MspkiGuiIdle -Rounds 1; [void]$seq.Add(('{0}={1}/{2}' -f $n, (& $tab), (& $nav))) }
            $r.CtrlDigits = ($seq -join ',')
            [void](& $key 'NumPad3' $true); Wait-MspkiGuiIdle -Rounds 1; $r.NumPad3 = (& $tab)
            [void](& $key 'F1'); Wait-MspkiGuiIdle -Rounds 1; $r.F1 = (& $tab); $r.F1Nav = (& $nav)
            $ui.NavList.SelectedIndex = 2; Wait-MspkiGuiIdle -Rounds 2; $r.NavClick = (& $tab)
            $r.PalettePages = (@(Get-MspkiGuiPalettePage | ForEach-Object { $_.Title + '=' + $_.Shortcut + '=' + $_.Action }) -join ',')
            $r.PaletteCommands = (@(Get-MspkiGuiPaletteCommand -Available (Get-MspkiGuiCommandAvailability) | ForEach-Object { $_.Action }) -join ',')
            $r.PaletteCa = @(Find-MspkiGuiPaletteItem -Query 'sub-ca2 serves' -Items $g.PaletteItems | Where-Object { [string]$_.Action -like 'pki:ca:*' }).Count
            $r.PaletteTpl = @(Find-MspkiGuiPaletteItem -Query 'template tlswebserver' -Items $g.PaletteItems | Where-Object { [string]$_.Action -eq 'pki:tpl:Example-TLSWebServer' }).Count

            # --- Hierarchy: keyboard only ------------------------------------------------------------------------------------------
            [void](& $key 'D1' $true); Wait-MspkiGuiIdle -Rounds 1
            [void]$ui.NavList.Focus(); Wait-MspkiGuiIdle -Rounds 1
            [void](& $key 'D3' $true); & $settle
            $r.OnPage = (& $tab)
            $r.HierRows = @($ui.PkiHierList.ItemsSource).Count
            $r.HierSummary = [string]$ui.TxtPkiHierSummary.Text
            $r.FirstPane = '{0}/{1}/{2}' -f $ui.PkiHost.Content.Kind, $ui.PkiHost.Content.Sub, $ui.PkiHost.Content.Title
            [void](& $key 'F6'); [void](& $key 'F6'); Wait-MspkiGuiIdle -Rounds 2
            $r.F6List = [bool]$ui.PkiHierList.IsKeyboardFocusWithin
            & $press ([System.Windows.Input.Key]::Down)
            $r.DownSelected = [string]$ui.PkiHierList.SelectedItem.Name
            $r.DownIndex = [int]$ui.PkiHierList.SelectedIndex
            $r.DownPane = [string]$ui.PkiHost.Content.Title
            & $press ([System.Windows.Input.Key]::Return)
            $r.EnterToPane = [bool]$ui.PkiHost.IsKeyboardFocusWithin
            [void](& $key 'F6'); Wait-MspkiGuiIdle -Rounds 1
            [void](& $key 'F6'); [void](& $key 'F6'); Wait-MspkiGuiIdle -Rounds 1
            # A real F1 key press from inside the page opens Learn; back with Ctrl+3.
            [void][System.Windows.Input.Keyboard]::Focus($ui.PkiHierList); Wait-MspkiGuiIdle -Rounds 1
            & $press ([System.Windows.Input.Key]::F1)
            $r.RealF1 = (& $tab)
            [void](& $key 'D3' $true); Wait-MspkiGuiIdle -Rounds 2

            # --- UI Automation reads the page ---------------------------------------------------------------------------------------
            $peerName = { param($el) $p = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($el); if ($null -eq $p) { '' } else { [string]$p.GetName() } }
            $hp = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.PkiHierList)
            $r.UiaListName = [string]$hp.GetName()
            $r.UiaRows = (@((& $peerTexts $hp) | Where-Object { $_ -like '*, *' } | Select-Object -Unique) -join ' || ')
            $unnamed = New-Object System.Collections.ArrayList
            foreach ($n in 'RbPkiHier', 'RbPkiTpl', 'RbPkiIssued', 'PkiHierList', 'PkiGrid', 'PkiIssuedGrid', 'FltPki', 'FltPkiCa', 'FltPkiPurpose', 'FltPkiIssued', 'FltPkiIssuedCa', 'ChipPkiAll', 'ChipPkiPub', 'ChipPkiNone', 'ChipPkiDis', 'ChipPkiRisk',
                'BtnPkiTplClear', 'BtnPkiTplCopy', 'BtnPkiTplExport', 'BtnPkiIssuedClear', 'BtnPkiIssuedCopy', 'BtnPkiIssuedExport', 'BtnPkiQuickClear', 'BtnPkiRun', 'PkiTileList', 'ChkIssued') {
                if ($null -eq $ui[$n]) { [void]$unnamed.Add($n + ' (missing)') } elseif (-not (& $peerName $ui[$n]) -and -not [System.Windows.Automation.AutomationProperties]::GetName($ui[$n])) { [void]$unnamed.Add($n) }
            }
            $stack = New-Object System.Collections.Stack; $stack.Push($ui.PkiHost)
            while ($stack.Count -gt 0) {
                $v = $stack.Pop()
                if (($v -is [System.Windows.Controls.Button] -or $v -is [System.Windows.Controls.TextBox]) -and -not [System.Windows.Automation.AutomationProperties]::GetName($v)) { [void]$unnamed.Add('pane ' + $v.GetType().Name) }
                if ($v -is [System.Windows.Media.Visual]) { for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v); $i++) { $stack.Push([System.Windows.Media.VisualTreeHelper]::GetChild($v, $i)) } }
            }
            $r.Unnamed = ($unnamed -join ',')

            # --- Templates: the matrix ------------------------------------------------------------------------------------------------
            Invoke-MspkiGuiCommand -Name 'pkitpl'; Wait-MspkiGuiIdle -Rounds 4
            $r.TplShown = [bool]$ui.PkiTplPanel.IsVisible
            $r.GridRows = [int]$ui.PkiGrid.Items.Count
            $r.GridCols = (@($ui.PkiGrid.Columns | ForEach-Object { if ($_.Header -is [string]) { [string]$_.Header } else { [string]$_.Header.Name } }) -join ',')
            $r.Frozen = [int]$ui.PkiGrid.FrozenColumnCount
            $r.Virtual = '{0}/{1}' -f [bool]$ui.PkiGrid.EnableRowVirtualization, [bool]$ui.PkiGrid.EnableColumnVirtualization
            $r.Showing = [string]$ui.TxtPkiTplShowing.Text
            $r.Chips = '{0}/{1}/{2}/{3}/{4}' -f $ui.RunPkiAll.Text, $ui.RunPkiPub.Text, $ui.RunPkiNone.Text, $ui.RunPkiDis.Text, $ui.RunPkiRisk.Text
            $r.Note = [string]$ui.TxtPkiTplNote.Tag; $r.NoteShort = [string]$ui.TxtPkiTplNote.Text
            $r.FirstRowPublished = [int]$ui.PkiGrid.Items[0]['PublishedOn']
            $r.LastRowPublished = [int]$ui.PkiGrid.Items[$ui.PkiGrid.Items.Count - 1]['PublishedOn']
            # UI Automation: the grid, a row and a cell with its word.
            $ui.PkiGrid.UpdateLayout()
            $gp = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.PkiGrid)
            $r.UiaGridName = [string]$gp.GetName()
            $rowPeers = @($gp.GetChildren() | Where-Object { $_.GetAutomationControlType() -eq [System.Windows.Automation.Peers.AutomationControlType]::DataItem })
            $r.UiaGridRows = $rowPeers.Count
            $r.UiaFirstRow = $(if ($rowPeers.Count -gt 0) { [string]$rowPeers[0].GetName() } else { '' })
            $texts = New-Object System.Collections.ArrayList
            $walk = New-Object System.Collections.Stack; if ($rowPeers.Count -gt 0) { $walk.Push($rowPeers[0]) }
            while ($walk.Count -gt 0) { $p = $walk.Pop(); $nm = [string]$p.GetName(); if ($nm) { [void]$texts.Add($nm) }; $kids = $p.GetChildren(); if ($null -ne $kids) { foreach ($k in $kids) { $walk.Push($k) } } }
            $r.UiaCellTexts = ($texts -join '|')
            $r.UiaHeaders = (@($gp.GetChildren() | Where-Object { $_.GetAutomationControlType() -eq [System.Windows.Automation.Peers.AutomationControlType]::Header } | ForEach-Object { @($_.GetChildren() | ForEach-Object { [string]$_.GetName() }) }) -join '|')
            # Keyboard inside the grid: arrows move the row and the cell; Enter goes to the details pane.
            Set-MspkiGuiFocusLater -Element $ui.PkiGrid; Wait-MspkiGuiIdle -Rounds 3
            $r.GridFocus = [bool]$ui.PkiGrid.IsKeyboardFocusWithin
            $before = [string]$ui.PkiGrid.SelectedItem['Name']
            & $press ([System.Windows.Input.Key]::Down)
            $r.GridDownMoved = ([string]$ui.PkiGrid.SelectedItem['Name'] -ne $before)
            $r.GridPane = '{0}/{1}' -f $ui.PkiHost.Content.Sub, $ui.PkiHost.Content.Title
            $c0 = $ui.PkiGrid.CurrentCell.Column
            & $press ([System.Windows.Input.Key]::Right)
            $r.GridRightMoved = ($ui.PkiGrid.CurrentCell.Column -ne $c0)
            & $press ([System.Windows.Input.Key]::Return)
            $r.GridEnterToPane = [bool]$ui.PkiHost.IsKeyboardFocusWithin
            # Filters: chips, CA (opens what the CA serves), search, Esc clears the search, no-match state.
            Set-MspkiGuiPkiChip -Chip 'Nowhere'; Wait-MspkiGuiIdle -Rounds 2
            $r.NowhereCount = [int]$ui.PkiGrid.Items.Count; $r.NowhereShowing = [string]$ui.TxtPkiTplShowing.Text
            Set-MspkiGuiPkiChip -Chip 'Disagree'; Wait-MspkiGuiIdle -Rounds 2
            $r.DisagreeRows = (@($ui.PkiGrid.Items | ForEach-Object { [string]$_['Name'] }) -join ',')
            Clear-MspkiGuiPkiMatrixFilter; Wait-MspkiGuiIdle -Rounds 1
            $ui.FltPkiCa.SelectedIndex = 2; Wait-MspkiGuiIdle -Rounds 3
            $r.CaFilterRows = [int]$ui.PkiGrid.Items.Count
            $r.CaFilterPane = '{0}/{1}' -f $ui.PkiHost.Content.Sub, $ui.PkiHost.Content.Title
            $serves = @($ui.PkiHost.Content.Sections | Where-Object { $_.Title -like 'What it serves*' })[0]
            $r.CaServes = [string]$serves.Title
            # A template of the CA's list opens in the same pane, and Back returns to the CA; Alt+Left does the same.
            Invoke-MspkiGuiPkiPaneCommand -Tag ([string]$serves.Links[0].Tag); Wait-MspkiGuiIdle -Rounds 2
            $r.PushedPane = '{0}/{1}' -f $ui.PkiHost.Content.Sub, [bool]$ui.PkiHost.Content.CanGoBack
            $r.AltLeft = [bool](Invoke-MspkiGuiShortcut -Key 'Left' -Ctrl $false -Alt $true -Shift $false); Wait-MspkiGuiIdle -Rounds 1
            $r.BackPane = '{0}/{1}' -f $ui.PkiHost.Content.Sub, $ui.PkiHost.Content.Title
            # A risk finding of a template opens the finding (with its walkthrough) in the pane, with a way back.
            Clear-MspkiGuiPkiMatrixFilter; Set-MspkiGuiPkiChip -Chip 'Risks'; Wait-MspkiGuiIdle -Rounds 2
            $ui.PkiGrid.SelectedIndex = 0; Wait-MspkiGuiIdle -Rounds 2
            $risk = @($ui.PkiHost.Content.Sections | Where-Object { $_.Title -like 'Risk findings*' })[0]
            Invoke-MspkiGuiPkiPaneCommand -Tag ([string]$risk.Findings[0].Id); Wait-MspkiGuiIdle -Rounds 2
            $r.FindingPane = '{0}/{1}' -f $ui.PkiHost.Content.Kind, [bool]$ui.PkiHost.Content.CanGoBack
            Invoke-MspkiGuiPkiPaneCommand -Tag 'Back'; Wait-MspkiGuiIdle -Rounds 1
            $r.FindingBack = [string]$ui.PkiHost.Content.Sub
            Clear-MspkiGuiPkiMatrixFilter
            [void](& $key 'F' $true); Wait-MspkiGuiIdle -Rounds 2
            $r.CtrlF = [bool]$ui.FltPki.IsKeyboardFocused
            $ui.FltPki.Text = 'no-such-template'; Wait-MspkiGuiIdle -Rounds 2
            $r.NoMatch = '{0}/{1}' -f [int]$ui.PkiGrid.Items.Count, [string]$ui.TxtPkiTplEmpty.Text
            $r.EscClears = (& $key 'Escape'); Wait-MspkiGuiIdle -Rounds 1
            $r.AfterEsc = [string]$ui.FltPki.Text
            # Copy and export.
            $ui.PkiGrid.SelectedIndex = 0; Wait-MspkiGuiIdle -Rounds 1
            $copy = Get-MspkiGuiPkiSelectedText -Grid Templates
            $r.CopyHead = ($copy -split "`r`n")[0].Substring(0, 30)
            $r.CopyLines = @($copy -split "`r`n").Count
            $path = Export-MspkiGuiPkiView -Grid Templates
            $r.ExportUnderRun = ([string]$path).StartsWith((Split-Path -Parent $estate), [StringComparison]::OrdinalIgnoreCase)
            $r.ExportHead = $(if ($path) { @(Get-Content -LiteralPath $path -TotalCount 1)[0] } else { '' })
            $r.ExportLines = $(if ($path) { @(Get-Content -LiteralPath $path).Count } else { 0 })

            # --- Issued certificates ----------------------------------------------------------------------------------------------------
            Invoke-MspkiGuiCommand -Name 'pkiissued'; & $settle
            $r.IssuedData = [bool]$ui.PkiIssuedData.IsVisible
            $r.IssuedRows = [int]$ui.PkiIssuedGrid.Items.Count
            $r.IssuedShowing = [string]$ui.TxtPkiIssuedShowing.Text
            $r.IssuedTiles = (@($ui.PkiTileList.ItemsSource | ForEach-Object { $_.Label + '=' + $_.Value }) -join ',')
            $r.IssuedPane = '{0}/{1}' -f $ui.PkiHost.Content.Sub, $ui.PkiHost.Content.Title
            $tile90 = @($ui.PkiTileList.ItemsSource | Where-Object { $_.Tag -eq 'q:exp90' })[0]
            Set-MspkiGuiPkiIssuedQuick -Tag 'q:exp90'; & $settle
            $r.QuickRows = '{0}={1}' -f [int]$ui.PkiIssuedGrid.Items.Count, [int]$tile90.Count
            $r.QuickChip = '{0}/{1}' -f [string]$ui.PkiQuickChip.Visibility, [string]$ui.TxtPkiQuick.Text
            Set-MspkiGuiPkiIssuedQuick -Tag 'q:all'; & $settle
            $ui.PkiIssuedGrid.SelectedIndex = 0; Wait-MspkiGuiIdle -Rounds 2
            $r.RowPane = '{0}/{1}' -f $ui.PkiHost.Content.Sub, [bool]$ui.PkiHost.Content.CanGoBack
            Invoke-MspkiGuiPkiPaneCommand -Tag 'Back'; Wait-MspkiGuiIdle -Rounds 1
            $r.RowBack = [string]$ui.PkiHost.Content.Sub
            $col = @($ui.PkiIssuedGrid.Columns | Where-Object { $_.SortMemberPath -eq 'ValidTo' })[0]
            Invoke-MspkiGuiPkiIssuedSort -Column $col; & $settle
            Invoke-MspkiGuiPkiIssuedSort -Column $col; & $settle
            $r.SortedDesc = ([datetime]$ui.PkiIssuedGrid.Items[0]['ValidTo'] -ge [datetime]$ui.PkiIssuedGrid.Items[$ui.PkiIssuedGrid.Items.Count - 1]['ValidTo'])
            $ipath = Export-MspkiGuiPkiView -Grid Issued
            $r.IssuedExportLines = $(if ($ipath) { @(Get-Content -LiteralPath $ipath).Count } else { 0 })

            # --- The run option: off by default, and passed to the engine only when on -----------------------------------------------
            $r.OptionDefault = [bool]$ui.ChkIssued.IsChecked
            $r.SummaryOff = [string]$ui.TxtOptionsSummary.Text
            $ui.ChkIssued.IsChecked = $true; Update-MspkiGuiOptionsSummary
            $r.SummaryOn = [string]$ui.TxtOptionsSummary.Text
            $ui.ChkIssued.IsChecked = $false; Update-MspkiGuiOptionsSummary

            # --- Every "no rows" state says why, and what to do ------------------------------------------------------------------------
            $states = New-Object System.Collections.ArrayList
            foreach ($f in @($notAsked, $missing, $denied)) {
                Open-MspkiGuiResultsFile -Path $f; & $settle
                Invoke-MspkiGuiCommand -Name 'pkiissued'; & $settle
                [void]$states.Add(('{0}|{1}|{2}|{3}|{4}' -f [bool]$ui.PkiIssuedState.IsVisible, [string]$ui.TxtPkiIssuedTitle.Text, [string]$ui.TxtPkiIssuedAction.Text, [string]$ui.BtnPkiIssuedAction.Tag, @($ui.PkiHierList.ItemsSource).Count))
            }
            $r.States = ($states -join ' ## ')
            # "Open run options" opens the strip (the last file opened is the permission state: its button shows the findings).
            Open-MspkiGuiResultsFile -Path $notAsked; & $settle
            Invoke-MspkiGuiCommand -Name 'pkiissued'; & $settle
            Invoke-MspkiGuiPkiIssuedAction -Tag ([string]$ui.BtnPkiIssuedAction.Tag); Wait-MspkiGuiIdle -Rounds 3
            $r.ActionUiaName = [string][System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.BtnPkiIssuedAction).GetName(); $r.ActionText = [string]$ui.TxtPkiIssuedAction.Text
            $r.ActionOpensOptions = [bool]$ui.ExpOptions.IsExpanded
            $ui.ExpOptions.IsExpanded = $false

            # --- 500 templates x 20 CAs: what the window's thread does, in milliseconds (median of three) ---------------------------------
            [GC]::Collect(); [GC]::WaitForPendingFinalizers(); [GC]::Collect()
            Open-MspkiGuiResultsFile -Path $big; & $settle
            Invoke-MspkiGuiCommand -Name 'pkitpl'; Wait-MspkiGuiIdle -Rounds 4
            $r.BigRows = [int]$ui.PkiGrid.Items.Count; $r.BigCols = [int]$ui.PkiGrid.Columns.Count
            $r.BigWorkerMs = [int]$g.Pki.BuildMs
            # Putting a new run's page on screen (FIX-12, prompt item 9): the opening above is the warm-up; the file is opened five times more
            # and the median of the five is held to the 50 ms rule (one sample failed now and then on a shared desktop, G7-10). Each sample
            # must come from a fresh apply: the page's state is replaced on every opening.
            $applies = New-Object System.Collections.ArrayList; $fresh = 0
            foreach ($i in 1..5) {
                $before = $g.Pki
                [GC]::Collect(); [GC]::WaitForPendingFinalizers(); [GC]::Collect()
                Open-MspkiGuiResultsFile -Path $big; & $settle
                Invoke-MspkiGuiCommand -Name 'pkitpl'; Wait-MspkiGuiIdle -Rounds 4
                if (-not [object]::ReferenceEquals($before, $g.Pki)) { $fresh++ }
                [void]$applies.Add([double]$g.Pki.ApplyMs)
            }
            $r.BigApplySamples = (@($applies | ForEach-Object { [int]$_ }) -join '/'); $r.BigApplyFresh = $fresh
            $r.BigApplyMs = @($applies | Sort-Object)[2]
            $realized = 0; for ($i = 0; $i -lt $ui.PkiGrid.Items.Count; $i++) { if ($null -ne $ui.PkiGrid.ItemContainerGenerator.ContainerFromIndex($i)) { $realized++ } }
            $r.BigRealizedRows = $realized

            $r.BigFilterMs = & $med { $ui.FltPki.Text = ('app {0}' -f $c.n); $ui.PkiGrid.UpdateLayout() }
            $r.BigClearMs = & $med { $ui.FltPki.Text = 'x'; $ui.FltPki.Text = ''; $ui.PkiGrid.UpdateLayout() }
            $chips = @('Published', 'Nowhere', 'All')
            $r.BigChipMs = & $med { Set-MspkiGuiPkiChip -Chip $chips[$c.n % 3]; $ui.PkiGrid.UpdateLayout() }
            Set-MspkiGuiPkiChip -Chip 'All'
            $r.BigSortMs = & $med { Invoke-MspkiGuiPkiMatrixSort -Column $ui.PkiGrid.Columns[7]; $ui.PkiGrid.UpdateLayout() }
            $sv = Find-MspkiGuiSnapshotVisual -Root $ui.PkiGrid -Test { param($v) $v -is [System.Windows.Controls.ScrollViewer] }
            $r.BigHasScroll = ($null -ne $sv)
            if ($null -ne $sv) {
                $r.BigPageDownMs = & $med { $sv.PageDown(); $ui.PkiGrid.UpdateLayout() }
                $r.BigPageRightMs = & $med { $sv.PageRight(); $ui.PkiGrid.UpdateLayout() }
                $sv.ScrollToHome(); $sv.ScrollToLeftEnd()
            }
            $r.BigSelectMs = & $med { $ui.PkiGrid.SelectedIndex = ($c.n % 40); $ui.PkiHost.UpdateLayout() }
            $r.BigTplPaneMs = & $med { $rv = $ui.PkiGrid.Items[$c.n % 40]; Show-MspkiGuiPkiPane -Tag ('tpl:' + [string]$rv['Name']); $ui.PkiHost.UpdateLayout() }
            $r.BigCaFilterMs = & $med { $ui.FltPkiCa.SelectedIndex = 1 + ($c.n % 3); $ui.PkiGrid.UpdateLayout() }
            Wait-MspkiGuiIdle -Rounds 3
            $r.BigCaPaneMs = & $med { Show-MspkiGuiPkiPane -Tag ('pkica:' + [string]@($g.Pki.Matrix.Columns)[$c.n % 5].Key); $ui.PkiHost.UpdateLayout() }
            $r.BigCaPaneLinks = @(@($ui.PkiHost.Content.Sections | Where-Object { $_.Title -like 'What it serves*' })[0].Links).Count
            $ui.FltPkiCa.SelectedIndex = 0
            $r.BigViewSwitchMs = & $med { Set-MspkiGuiPkiView -Mode Hierarchy; $ui.PkiHierPanel.UpdateLayout(); $sw.Restart(); Set-MspkiGuiPkiView -Mode Templates; $ui.PkiGrid.UpdateLayout() }

            # --- 50,000 issued rows: read in the worker; the window's thread only takes the finished view ---------------------------
            . (Join-Path $folder '..\..\tests\TestTiming.ps1')
            # FIX-14: the ask is timed on a freshly opened run each time; the median of five after a warm-up.
            $r.LargeAskMs = [math]::Round((Measure-TestMedianOfFive {
                        [void](Open-MspkiGuiResultsFile -Path $large); [void](& $settle)
                        $sw = [Diagnostics.Stopwatch]::StartNew()
                        [void](Invoke-MspkiGuiCommand -Name 'pkiissued')
                        $sw.Elapsed.TotalMilliseconds
                        [void](& $settle)
                    }), 1)
            $r.LargeRows = [int]$ui.PkiIssuedGrid.Items.Count
            $r.LargeShowing = [string]$ui.TxtPkiIssuedShowing.Text
            $r.LargeNotice = (@($ui.PkiNoticeList.ItemsSource) -join ' ')
            $r.LargeReadMs = [int]$g.PkiIssued.LastWorkerMs
            $realized = 0; for ($i = 0; $i -lt 400; $i++) { if ($null -ne $ui.PkiIssuedGrid.ItemContainerGenerator.ContainerFromIndex($i)) { $realized++ } }
            $r.LargeRealizedRows = $realized
            # Applying a view the worker made (filter and sort are done there): what the window's thread pays.
            $table = $ui.PkiIssuedGrid.ItemsSource.Table
            $views = @(foreach ($q in @('q:revoked', '', 'q:exp90')) {
                    $sw = [Diagnostics.Stopwatch]::StartNew()
                    $dv = New-Object System.Data.DataView($table, (Get-MspkiGuiIssuedFilter -Quick $q -AsOf (Get-MspkiGuiPkiAsOf)), 'ValidTo DESC, RequestId ASC', [System.Data.DataViewRowState]::CurrentRows)
                    [pscustomobject]@{ Kind = 'IssuedView'; Gen = [int]$g.MapGen; Error = ''; Rows = $table.Rows.Count; Shown = $dv.Count; View = $dv; Seq = 0; Ms = [int]$sw.ElapsedMilliseconds }
                })
            $r.LargeViewWorkerMs = (@($views | ForEach-Object { [int]$_.Ms }) -join '/')

            $r.LargeApplyMs = & $med { $v = $views[$c.n % $views.Count]; $v.Seq = [int]$g.PkiIssued.Seq; Complete-MspkiGuiPkiIssuedJob -Result $v; $ui.PkiIssuedGrid.UpdateLayout() }
            $sv2 = Find-MspkiGuiSnapshotVisual -Root $ui.PkiIssuedGrid -Test { param($v) $v -is [System.Windows.Controls.ScrollViewer] }
            if ($null -ne $sv2) {
                $r.LargePageDownMs = & $med { $sv2.PageDown(); $ui.PkiIssuedGrid.UpdateLayout() }
                $r.LargeJumpMs = & $med { $sv2.ScrollToVerticalOffset(($c.n * 4099) % [math]::Max(1, $sv2.ScrollableHeight)); $ui.PkiIssuedGrid.UpdateLayout() }
            }
            $r.LargeSelectMs = & $med { $ui.PkiIssuedGrid.SelectedIndex = ($c.n % 30); $ui.PkiHost.UpdateLayout() }
            $r.LargeRowPaneMs = & $med { Show-MspkiGuiPkiIssuedRow -Row $ui.PkiIssuedGrid.Items[$c.n % 30]; $ui.PkiHost.UpdateLayout() }
            $r.LargeTypeMs = & $med { $ui.FltPkiIssued.Text = ('device0{0}' -f ($c.n % 10)) }
            & $settle
            $r.LargeSearchRows = [int]$ui.PkiIssuedGrid.Items.Count
            # --- A5-13: a run opened from the dialog, Ctrl+O or the History page is read off the window's thread -----------------------
            $global:TestMsgs = New-Object System.Collections.ArrayList
            function Show-MspkiGuiMessage { param($Text, $Title, $Icon) [void]$global:TestMsgs.Add([string]$Text) }
            $bad = Join-Path $outRoot 'bad\results.json'; [void][System.IO.Directory]::CreateDirectory((Split-Path -Parent $bad)); [System.IO.File]::WriteAllText($bad, '{ "not": "a results file" }')
            $before = [string]$g.Data.ResultsPath
            # FIX-14: the median of five after a warm-up; each time the earlier run is put back on show first.
            $r.OpenAskMs = [math]::Round((Measure-TestMedianOfFive {
                        if ([string]$g.Data.ResultsPath -ne $before) { [void](Open-MspkiGuiResultsFile -Path $before); [void](& $settle) }
                        $sw = [Diagnostics.Stopwatch]::StartNew(); [void](Open-MspkiGuiResultsFile -Path $missing -Background); $askMs = $sw.Elapsed.TotalMilliseconds
                        $r.OpenAskStillOld = ([string]$g.Data.ResultsPath -eq $before)
                        $r.OpenAskQueued = ($null -ne $g.MapJob -or $g.MapQueue.Count -gt 0)
                        [void](& $settle)
                        $askMs
                    }), 1)
            $r.OpenShown = ([string]$g.Data.ResultsPath -eq $missing)
            $r.OpenTab = (& $tab)
            $r.OpenNote = [string]$ui.TxtNote.Text; $r.OpenNoteTip = [string]$ui.TxtNote.ToolTip
            $r.OpenFindings = [int]$g.Rows.Count
            $r.OpenHier = @($ui.PkiHierList.ItemsSource).Count
            $r.HierOrder = (@($ui.PkiHierList.ItemsSource | Where-Object { $_.Node.Enterprise } | ForEach-Object { [string]$_.Node.CAName }) -join ","); $r.HeadlineFull = [string]$g.HeadlineText; $r.BannerAsOf = [string]$ui.BannerAsOf.Text; $r.CardOrder = (@($ui.CaList.ItemsSource | ForEach-Object { [string]$_.Name }) -join ","); $r.CardPlaces = (@($ui.CaList.ItemsSource | ForEach-Object { [string]$_.Place }) -join " | "); $r.HierLink = [string]$ui.BtnOpenHierarchy.Visibility
            $ui.BtnOpenHierarchy.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); Wait-MspkiGuiIdle -Rounds 2; $r.HierLinkTab = (& $tab); $r.HierLinkView = [bool]$ui.RbPkiHier.IsChecked
            $ui.Tabs.SelectedItem = $ui.TabSummary; Wait-MspkiGuiIdle -Rounds 1
            $r.BannerTitle = [string]$ui.BannerTitle.Text; $r.BannerDetail = [string]$ui.BannerDetail.Text; $r.BannerDetailShown = [string]$ui.BannerDetail.Visibility
            Open-MspkiGuiResultsFile -Path $bad -Background; & $settle
            $r.OpenBadKept = ([string]$g.Data.ResultsPath -eq $missing)
            $r.OpenBadMessage = ($global:TestMsgs -join ' | ')
            # --- A5-23: Explain mode through the deferred path (what a live run uses): terms that arrive later are explained too ------
            $ui.Tabs.SelectedItem = $ui.TabSummary; Wait-MspkiGuiIdle -Rounds 1
            $ui.TglExplain.IsChecked = $true; [void](Update-MspkiGuiExplain); Wait-MspkiGuiIdle -Rounds 2
            Open-MspkiGuiResultsFile -Path $estate -Background; & $settle
            $r.ExplainTab = (& $tab)
            $r.ExplainAfterDeferred = [int]$g.ExplainSaved.Count
            [void](Update-MspkiGuiExplain)
            $r.ExplainComplete = [int]$g.ExplainSaved.Count
            $ui.TglExplain.IsChecked = $false; [void](Update-MspkiGuiExplain)
            $win.Close()
            [pscustomobject]$r
        })
    $script:W = @($script:R | Where-Object { $_ -isnot [string] })[-1]
    $script:Msg = @($script:R | Where-Object { $_ -is [string] })
    # The numbers of this run, for docs/GUI-DESIGN.md (kept with the test output, never in the repository).
    $script:W | Format-List | Out-String -Width 400 | Write-Host
}

Describe 'Navigation and shortcuts (GUI-DESIGN 11.2)' {
    It 'opened without a Windows message box' { $script:Msg.Count | Should -Be 0 }
    It 'shows "CAs and templates" third in the navigation pane' {
        $script:W.NavOrder | Should -Be 'TabSummary,TabFindings,TabPki,TabMap,TabTimeline,TabObjects,TabServices,TabHistory,TabLog,TabQuantum,TabMigration,TabLearn'
        $script:W.StartTab | Should -Be 'TabSummary'; $script:W.StartNav | Should -Be 'TabSummary'
        $script:W.NavClick | Should -Be 'TabPki'
    }
    It 'opens the pages in navigation order with Ctrl+1 to Ctrl+9, and the navigation pane follows' {
        $script:W.CtrlDigits | Should -Be '1=TabSummary/TabSummary,2=TabFindings/TabFindings,3=TabPki/TabPki,4=TabMap/TabMap,5=TabTimeline/TabTimeline,6=TabObjects/TabObjects,7=TabServices/TabServices,8=TabHistory/TabHistory,9=TabLog/TabLog'
    }
    It 'accepts the number pad (A5-22) and opens Learn with F1' {
        $script:W.NumPad3 | Should -Be 'TabPki'
        $script:W.F1 | Should -Be 'TabLearn'; $script:W.F1Nav | Should -Be 'TabLearn'
    }
    It 'takes F1 as a real key press from inside the page (A5-28)' { $script:W.RealF1 | Should -Be 'TabLearn' }
    It 'says the same shortcuts in the navigation tooltips and in the palette' {
        $script:W.NavTips | Should -Be 'Overview (Ctrl+1)|Findings (Ctrl+2)|CAs and templates (Ctrl+3)|Discovery map (Ctrl+4)|Timeline (Ctrl+5)|Objects (Ctrl+6)|PKI services (Ctrl+7)|History (Ctrl+8)|Run log (Ctrl+9)|Quantum Readiness (Ctrl+Shift+Q)|Plan a migration (Ctrl+Shift+M)|Learn (F1)'
        $script:W.PalettePages | Should -BeLike '*Go to CAs and templates=Ctrl+3=page:9*'
        $script:W.PalettePages | Should -BeLike '*Go to Discovery map=Ctrl+4=page:2*'
        $script:W.PalettePages | Should -BeLike '*Go to Learn=F1=page:8'
    }
    It 'has the page''s views, exports, CAs and templates in the palette' {
        foreach ($c in 'cmd:pkihier', 'cmd:pkitpl', 'cmd:pkiissued', 'cmd:pkiexport') { $script:W.PaletteCommands | Should -BeLike ('*' + $c + '*') }
        $script:W.PaletteCa | Should -BeGreaterThan 0
        $script:W.PaletteTpl | Should -Be 1
    }
}

Describe 'Hierarchy view in the window (B1)' {
    It 'is reached by keyboard alone and shows every CA under its root' {
        $script:W.OnPage | Should -Be 'TabPki'
        $script:W.HierRows | Should -Be 6
        $script:W.HierSummary | Should -BeLike '3 hierarchies*2 offline roots (expected to be off)*'
        $script:W.FirstPane | Should -BeLike 'Pki/CA/*'
        $script:W.F6List | Should -BeTrue
    }
    It 'moves with the arrow keys, opens the CA in the pane, and Enter goes to the pane' {
        $script:W.DownIndex | Should -Be 1
        $script:W.DownPane | Should -Be $script:W.DownSelected
        $script:W.EnterToPane | Should -BeTrue
    }
    It 'is read by UI Automation: the list, and each row as one sentence' {
        $script:W.UiaListName | Should -Be 'CA hierarchy'
        $script:W.UiaRows | Should -BeLike '*Example-Sub-CA2, Enterprise subordinate CA under Example-Root-CA2, status: *, valid until *, CRL healthy, 2 templates*'
        $script:W.UiaRows | Should -BeLike '*Example-Root-CA2, Offline root CA, expected to be off*'
    }
    It 'gives every control of the page, and every button and value in its pane, an accessible name' { $script:W.Unnamed | Should -Be '' }
}

Describe 'Template and CA matrix in the window (B2)' {
    It 'shows templates as rows and CAs as columns, virtualised, with the first column frozen' {
        $script:W.TplShown | Should -BeTrue
        $script:W.GridCols | Should -Be 'Template,Findings,Example Issuing CA 01,Example-Sub-CA2,Example Issuing CA 02'
        $script:W.Frozen | Should -Be 1
        $script:W.Virtual | Should -Be 'True/True'
        $script:W.GridRows | Should -BeGreaterThan 8
        $script:W.Showing | Should -BeLike 'Showing all * templates'
    }
    It 'keeps the templates published on no CA in the grid, after the published ones, with a chip that shows only them' {
        $script:W.FirstRowPublished | Should -BeGreaterThan 0
        $script:W.LastRowPublished | Should -Be 0
        $script:W.NowhereCount | Should -Be ([int](($script:W.Chips -split '/')[2]))
        $script:W.NowhereShowing | Should -BeLike 'Showing * of * templates'
    }
    It 'flags AD and the CA disagreeing, and names a CA the run could not read' {
        $script:W.DisagreeRows | Should -Be 'Example-UserAuth'
        # GUI-2 A3: one short line on screen; the whole sentence is its tooltip and accessible name.
        $script:W.Note | Should -BeLike 'One CA was not read in this run: Example Issuing CA 02.*"AD says so"*'
        $script:W.NoteShort | Should -BeLike 'Not read in this run: *Issuing CA 02. Its column shows what Active Directory lists.'
    }
    It 'is read by UI Automation: the grid, its column headers, a row and the words of its cells' {
        $script:W.UiaGridName | Should -Be 'Templates and CAs'
        $script:W.UiaGridRows | Should -BeGreaterThan 3
        $script:W.UiaFirstRow | Should -BeLike '*: *'
        $script:W.UiaCellTexts | Should -BeLike '*Published*'
        $script:W.UiaHeaders | Should -BeLike '*Template*'
    }
    It 'has full keyboard navigation inside the grid' {
        $script:W.GridFocus | Should -BeTrue
        $script:W.GridDownMoved | Should -BeTrue
        $script:W.GridRightMoved | Should -BeTrue
        $script:W.GridPane | Should -BeLike 'Template/*'
        $script:W.GridEnterToPane | Should -BeTrue
    }
    It 'shows what a CA serves when the CA is selected, with a way to a template and back' {
        $script:W.CaFilterRows | Should -Be 3
        $script:W.CaFilterPane | Should -Be 'CA/Example-Sub-CA2'
        $script:W.CaServes | Should -Be 'What it serves (3 templates)'
        $script:W.PushedPane | Should -Be 'Template/True'
        $script:W.AltLeft | Should -BeTrue
        $script:W.BackPane | Should -Be 'CA/Example-Sub-CA2'
    }
    It 'links a template''s risk finding to the finding itself, and back' {
        $script:W.FindingPane | Should -Be 'Finding/True'
        $script:W.FindingBack | Should -Be 'Template'
    }
    It 'searches with Ctrl+F, says when nothing matches and clears with Esc (A5-22)' {
        $script:W.CtrlF | Should -BeTrue
        $script:W.NoMatch | Should -Be '0/No template matches the search and the filters.'
        $script:W.EscClears | Should -BeTrue
        $script:W.AfterEsc | Should -Be ''
    }
    It 'copies the selected rows and exports the rows on show to a CSV in the run''s folder' {
        $script:W.CopyHead | Should -BeLike 'Template*Display name*'
        $script:W.CopyLines | Should -Be 2
        $script:W.ExportUnderRun | Should -BeTrue
        $script:W.ExportHead | Should -BeLike '*"Template","Display name"*"CA: Example-Sub-CA2"*'
        $script:W.ExportLines | Should -Be ($script:W.GridRows + 1)
    }
}

Describe 'Issued certificates in the window (B3)' {
    It 'shows the tiles, the table and the summary pane when the run read them' {
        $script:W.IssuedData | Should -BeTrue
        $script:W.IssuedRows | Should -BeGreaterThan 100
        $script:W.IssuedShowing | Should -BeLike 'Showing all * certificates'
        $script:W.IssuedTiles | Should -BeLike 'All=*,Next 30 days=*,Next 60 days=*,Next 90 days=*,On no CA=*,Revoked=*,Expired=*'
        $script:W.IssuedPane | Should -BeLike 'IssuedSummary/* certificates from * CA*'
    }
    It 'filters the table from a summary tile and names the filter in a removable chip' {
        $parts = $script:W.QuickRows -split '='
        $parts[0] | Should -Be $parts[1]
        $script:W.QuickChip | Should -Be 'Visible/Expire within 90 days of the run'
    }
    It 'opens a certificate in the pane and goes back to the summary' {
        $script:W.RowPane | Should -Be 'Issued/True'
        $script:W.RowBack | Should -Be 'IssuedSummary'
    }
    It 'sorts in the worker and exports what is on show' {
        $script:W.SortedDesc | Should -BeTrue
        $script:W.IssuedExportLines | Should -Be ($script:W.IssuedRows + 1)
    }
    It 'has the opt-in in the run options, off by default, and says so in the summary line only when on' {
        $script:W.OptionDefault | Should -BeFalse
        $script:W.SummaryOff | Should -Not -BeLike '*issued certificates*'
        $script:W.SummaryOn | Should -BeLike '*issued certificates on'
    }
    It 'says exactly why there are no rows: not requested, component not present, permission denied' {
        $s = $script:W.States -split ' ## '
        $s[0] | Should -BeLike 'True|Issued certificates were not read in this run|Open run options|options|*'
        $s[1] | Should -BeLike 'True|This computer cannot read what the CAs issued|Show the findings|findings|*'
        $s[2] | Should -BeLike 'True|This account may not read what the CAs issued|Show the findings|findings|*'
        $script:W.ActionOpensOptions | Should -BeTrue
        $script:W.ActionText | Should -Not -BeNullOrEmpty
        $script:W.ActionUiaName | Should -Be $script:W.ActionText -Because 'the button is named for screen readers by what it says (full suite, Audit 2 L11)'
    }
}

Describe 'The 50 ms rule on the page (measured)' -Tag 'Perf' {
    It 'virtualises 500 templates x 20 CAs: only the rows on screen exist' -Tag 'Perf' {
        $script:W.BigRows | Should -BeGreaterOrEqual 500
        $script:W.BigCols | Should -Be 22
        # (Row counts, not times: compared as numbers so the timing rules of the test suite do not read them as budgets.)
        ([int]$script:W.BigRealizedRows -lt 60) | Should -BeTrue
        $script:W.BigHasScroll | Should -BeTrue
    }
    It 'keeps every action on the matrix under 50 ms of the window''s thread' -Tag 'Perf' {
        foreach ($k in 'BigFilterMs', 'BigClearMs', 'BigChipMs', 'BigSortMs', 'BigPageDownMs', 'BigPageRightMs', 'BigSelectMs', 'BigTplPaneMs', 'BigCaFilterMs', 'BigCaPaneMs', 'BigViewSwitchMs') { [double]$script:W.$k | Should -BeLessThan (Get-TestPerfBudget 50) -Because $k }
    }
    It 'puts a new run''s hierarchy and matrix on screen in one short step (median of five openings after a warm-up)' -Tag 'Perf' {
        ('apply samples: {0} ms' -f $script:W.BigApplySamples) | Write-Host
        [int]$script:W.BigApplyFresh | Should -Be 5
        [double]$script:W.BigApplyMs | Should -BeLessThan (Get-TestPerfBudget 50)
    }
    It 'reads 50,000 issued rows in the background and says the list was capped' -Tag 'Perf' {
        $script:W.LargeRows | Should -Be 50000
        $script:W.LargeShowing | Should -Be 'Showing all 50,000 certificates'
        $script:W.LargeNotice | Should -BeLike 'Capped: the first * rows of Example-Sub-CA2*The CA holds more*'
        [double]$script:W.LargeAskMs | Should -BeLessThan (Get-TestPerfBudget 50)
        ([int]$script:W.LargeRealizedRows -lt 80) | Should -BeTrue
    }
    It 'keeps every action on the 50,000-row table under 50 ms of the window''s thread' -Tag 'Perf' {
        foreach ($k in 'LargeApplyMs', 'LargePageDownMs', 'LargeJumpMs', 'LargeSelectMs', 'LargeRowPaneMs', 'LargeTypeMs') { [double]$script:W.$k | Should -BeLessThan (Get-TestPerfBudget 50) -Because $k }
        ([int]$script:W.LargeSearchRows -lt 50000) | Should -BeTrue
    }
}

Describe 'Opening an earlier run does not hold the window (AUDIT-5 A5-13)' -Tag 'Perf' {
    It 'asks the background worker and returns at once; the run on show stays until the new one is read' -Tag 'Perf' {
        [double]$script:W.OpenAskMs | Should -BeLessThan (Get-TestPerfBudget 50)
        $script:W.OpenAskStillOld | Should -BeTrue
        $script:W.OpenAskQueued | Should -BeTrue
    }
    It 'then shows the run: Overview first, every page built, the notice without a file path (the path is its tooltip)' {
        $script:W.OpenShown | Should -BeTrue
        $script:W.OpenTab | Should -Be 'TabSummary'
        $script:W.OpenFindings | Should -BeGreaterThan 0
        $script:W.OpenHier | Should -BeGreaterThan 0
        $script:W.OpenNote | Should -BeLike 'Earlier run*Nothing was scanned: this is what that run saw.*'
        $script:W.OpenNote | Should -Not -Match 'results\.json'
        $script:W.OpenNoteTip | Should -BeLike 'Results file: *results.json'
    }
    It 'sets a short headline in title type and the rest of the sentence below it (A5-14)' {
        $script:W.BannerTitle | Should -Not -BeNullOrEmpty
        ((@($script:W.BannerTitle -split '\s+').Count) -lt 26) | Should -BeTrue
        if ($script:W.BannerDetail) { $script:W.BannerDetailShown | Should -Be 'Visible' } else { $script:W.BannerDetailShown | Should -Be 'Collapsed' }
        $script:W.BannerAsOf | Should -BeLike 'As of *UTC'
        $script:W.HeadlineFull | Should -BeLike 'As of *UTC: *' -Because 'the executive summary starts with the whole sentence'
        $script:W.HeadlineFull | Should -BeLike ('*' + $script:W.BannerTitle.Substring(1) + '*')
    }
    It 'orders the Overview''s CA cards by hierarchy, says where each CA sits, and links to the hierarchy (B1)' {
        $script:W.HierOrder | Should -Not -BeNullOrEmpty
        $script:W.CardOrder | Should -Be $script:W.HierOrder -Because 'the cards follow the Hierarchy view'
        $script:W.CardPlaces | Should -BeLike '*Hierarchy * of * issued by Example-Root-CA2 (offline root CA, expected to be off)*'
        @($script:W.CardPlaces -split ' \| ' | Where-Object { -not $_ }).Count | Should -Be 0 -Because 'every card says where its CA sits'
        $script:W.HierLink | Should -Be 'Visible'
        $script:W.HierLinkTab | Should -Be 'TabPki'
        $script:W.HierLinkView | Should -BeTrue
    }
    It 'keeps Explain mode complete when the results arrive page by page, as after a live run (A5-23)' {
        $script:W.ExplainTab | Should -Be 'TabSummary'
        $script:W.ExplainComplete | Should -BeGreaterThan 5
        $script:W.ExplainAfterDeferred | Should -Be $script:W.ExplainComplete -Because 'every term on the Overview is underlined without the user turning Explain off and on'
    }
    It 'says in plain words when the file is not a results file, and keeps the run on show' {
        $script:W.OpenBadKept | Should -BeTrue
        $script:W.OpenBadMessage | Should -BeLike 'This file is not a results.json written by MSPKI Health Check*'
    }
}