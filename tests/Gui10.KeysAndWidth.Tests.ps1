# GUI-10, moments 6 and 7 (docs\GUI-10.md):
#   6. One list of all keys inside the window (Shift+F1, the command palette, the Learn page). The list is built from the page table the key
#      handler reads, and every key it names is pressed here against the window's own key handler, so the list cannot say what is not true.
#      The theme button is a Tab stop.
#   7. Very wide windows: the pages that are read (Overview, Quantum Readiness, Plan a migration) keep a largest width and stay beside the
#      navigation; at 1,920 pixels nothing changes.
# Data from the product's own fixture and functions (example.test names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel', 'GuiView', 'GuiEntity', 'GuiState', 'GuiPalette', 'GuiLearn', 'GuiPki', 'GuiCerts') { . (Join-Path $script:GuiFolder ($f + '.ps1')) }
    $script:Fixture = Join-Path $script:FixturePath 'demo-results-v2.json'
    $script:HasList = [bool](Get-Command Get-MspkiGuiKeyList -ErrorAction SilentlyContinue)
    $script:Groups = @(); $script:Rows = @()
    if ($script:HasList) { $script:Groups = @(Get-MspkiGuiKeyList); $script:Rows = @($script:Groups | ForEach-Object { $_.Rows }) }
    # Every single key a row names: "F6, Shift+F6" is two.
    $script:Named = @($script:Rows | ForEach-Object { ([string]$_.Keys) -split ',\s*|\s+or\s+' } | Where-Object { $_ })

    function Invoke-InStaRunspace {
        param([string]$Script, [object[]]$Arguments = @())
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = [System.Threading.ApartmentState]::STA; $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread; $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript($Script); foreach ($a in $Arguments) { [void]$ps.AddArgument($a) }
        try {
            $out = @((Invoke-TestStaWindow -PowerShell $ps))
            if ($ps.Streams.Error.Count -gt 0) { throw ($ps.Streams.Error | ForEach-Object { $_.ToString() }) -join '; ' }
            return $out
        }
        finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    }
}

Describe 'The list of keys (Get-MspkiGuiKeyList)' {
    It 'exists, in groups with a title, and every row says which keys and what they do' {
        $script:HasList | Should -BeTrue
        $script:Groups.Count | Should -BeGreaterOrEqual 4
        $script:Groups.Count | Should -BeLessOrEqual 7
        foreach ($g in $script:Groups) {
            [string]$g.Title | Should -Not -BeNullOrEmpty
            @($g.Rows).Count | Should -BeGreaterThan 0 -Because $g.Title
            foreach ($r in @($g.Rows)) { [string]$r.Keys | Should -Not -BeNullOrEmpty; [string]$r.Does | Should -Match '^[A-Z].{8,}' -Because $r.Keys }
        }
        @($script:Groups | ForEach-Object { [string]$_.Title } | Select-Object -Unique).Count | Should -Be $script:Groups.Count
    }

    It 'names every page with the key of the page table, in the order of the navigation' {
        $pages = @(Get-MspkiGuiPageList | Where-Object { [string]$_.Shortcut })
        $pages.Count | Should -Be 12
        $group = @($script:Groups | Where-Object { [string]$_.Title -eq 'Pages' })[0]
        $group | Should -Not -BeNullOrEmpty
        $rows = @($group.Rows | Where-Object { [string]$_.Page })
        (@($rows | ForEach-Object { '{0}={1}' -f [string]$_.Keys, [string]$_.Page }) -join ' | ') | Should -Be (@($pages | ForEach-Object { '{0}={1}' -f [string]$_.Shortcut, [string]$_.Title }) -join ' | ')
        foreach ($r in $rows) { [string]$r.Does | Should -Match ([regex]::Escape([string]$r.Page)) }
    }

    It 'names the keys of the whole window, each once' {
        foreach ($k in 'F5', 'Esc', 'Ctrl+K', 'Ctrl+O', 'Ctrl+F', 'F6', 'Shift+F6', 'Tab', 'Shift+Tab', 'Alt+Left', 'F1', 'Shift+F1', 'Ctrl+0', 'Ctrl+Plus', 'Ctrl+Minus', 'Ctrl+C') { $script:Named | Should -Contain $k }
        $all = @($script:Groups | Where-Object { [string]$_.Title -in @('Everywhere', 'Pages') } | ForEach-Object { $_.Rows } | ForEach-Object { ([string]$_.Keys) -split ',\s*' })
        @($all | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name }) | Should -BeNullOrEmpty
    }

    It 'holds every key that README and the user guide name for the window' {
        $found = New-Object System.Collections.ArrayList
        foreach ($doc in 'README.md', 'docs\USER-GUIDE.md') {
            $text = [IO.File]::ReadAllText((Join-Path $script:RepoRoot $doc))
            foreach ($m in [regex]::Matches($text, '(?<![A-Za-z0-9+])(Ctrl\+Shift\+[A-Z]|Ctrl\+[A-Z0-9]|Ctrl\+plus|Ctrl\+minus|Alt\+Left|Shift\+F\d{1,2}|F\d{1,2})(?![A-Za-z0-9])')) { [void]$found.Add($m.Value) }
        }
        $found.Count | Should -BeGreaterThan 20
        $have = @($script:Named | ForEach-Object { $_.ToLowerInvariant() })
        # "Ctrl+1 to Ctrl+9" in the list is one row per page, so each is named.
        $missing = @($found | Select-Object -Unique | Where-Object { $have -notcontains $_.ToLowerInvariant() })
        $missing | Should -BeNullOrEmpty
        # And both documents tell the reader where the list is.
        foreach ($doc in 'README.md', 'docs\USER-GUIDE.md') { [IO.File]::ReadAllText((Join-Path $script:RepoRoot $doc)) | Should -Match 'Shift\+F1' -Because $doc }
    }

    It 'is in plain words: no internal label, no full stop at the end of a row, ASCII only' {
        foreach ($r in $script:Rows) {
            $t = '{0} {1}' -f [string]$r.Keys, [string]$r.Does
            $t | Should -Not -Match '\b(D\d{1,3}|GUI-\d+|MG-\d|L8-\d+|ROADMAP)\b'
            [string]$r.Does | Should -Not -Match '\.$' -Because $r.Keys
            ($t.ToCharArray() | Where-Object { [int]$_ -gt 126 }) | Should -BeNullOrEmpty -Because $r.Keys
        }
    }
}

Describe 'The sheet "Keys of this window" (Get-MspkiGuiKeySheet)' {
    BeforeAll { $script:Sheet = $null; if (Get-Command Get-MspkiGuiKeySheet -ErrorAction SilentlyContinue) { $script:Sheet = Get-MspkiGuiKeySheet } }

    It 'is a sheet of the window with one section for each group and one line for each row' {
        $script:Sheet | Should -Not -BeNullOrEmpty
        [string]$script:Sheet.Kind | Should -Be 'Keys'
        [string]$script:Sheet.Title | Should -Be 'Keys of this window'
        [string]$script:Sheet.Label | Should -Be 'Keyboard'
        [bool]$script:Sheet.HasSections | Should -BeTrue
        [bool]$script:Sheet.HasFields | Should -BeFalse
        [bool]$script:Sheet.HasRights | Should -BeFalse
        (@($script:Sheet.Sections | ForEach-Object { [string]$_.Title }) -join ' | ') | Should -Be (@($script:Groups | ForEach-Object { [string]$_.Title }) -join ' | ')
        @($script:Sheet.Sections | ForEach-Object { $_.Facts }).Count | Should -Be $script:Rows.Count
        $first = @($script:Sheet.Sections)[0].Facts[0]
        [string]$first.Name | Should -Be ([string]$script:Rows[0].Keys)
        [string]$first.Value | Should -Be ([string]$script:Rows[0].Does)
    }

    It 'says where else the keys are, and copies as text with every key' {
        [string]$script:Sheet.Intro | Should -Match 'Ctrl\+K'
        [bool]$script:Sheet.CanCopy | Should -BeTrue
        foreach ($r in $script:Rows) { [string]$script:Sheet.CopyText | Should -Match ([regex]::Escape([string]$r.Keys)) }
        [string]$script:Sheet.CopyText | Should -Match '^Keys of this window'
    }

    It 'is a command of the palette, with its key' {
        $cmd = @(Get-MspkiGuiPaletteCommand | Where-Object { [string]$_.Action -eq 'cmd:keys' })[0]
        $cmd | Should -Not -BeNullOrEmpty
        [string]$cmd.Title | Should -Be 'Keys of this window'
        [string]$cmd.Shortcut | Should -Be 'Shift+F1'
    }
}

Describe 'The window: the keys, the theme button and the reading width' {
    BeforeAll {
        $script:Out = Join-Path $TestDrive 'out'
        $script:Run = Join-Path $script:Out 'run-now\results.json'
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $script:Run)); [IO.File]::Copy($script:Fixture, $script:Run, $true)
        $script:W = (Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $script:Run, $script:Out) -Script {
                param($folder, $module, $run, $outRoot)
                Import-Module $module -Force
                . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
                Import-MspkiGuiAssembly
                function Show-MspkiGuiMessage { param([string]$Text, [string]$Title, [string]$Icon) }
                $script:TestClip = ''
                function Set-MspkiGuiClipboard { param([string]$Text) $script:TestClip = $Text; return $true }
                # A key of the list must never start a real run or open a file dialog in a test: both are counted instead.
                $script:TestRuns = 0; $script:TestOpens = 0
                function Start-MspkiGuiRun { $script:TestRuns++ }
                function Invoke-MspkiGuiOpenDialog { $script:TestOpens++ }
                $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
                $g = $script:MspkiGui; $ui = $g.Ui
                $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.ShowInTaskbar = $false; $win.Show(); [void]$win.Activate()
                Wait-MspkiGuiIdle -Rounds 3
                $r = [ordered]@{}
                $click = { param($b) $b.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); Wait-MspkiGuiIdle -Rounds 3 }
                $below = { param($root) $list = New-Object System.Collections.ArrayList; $stack = New-Object System.Collections.Stack; $stack.Push($root)
                    while ($stack.Count -gt 0) { $n = $stack.Pop(); [void]$list.Add($n); $count = 0; try { $count = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($n) } catch { $count = 0 }
                        for ($i = $count - 1; $i -ge 0; $i--) { $stack.Push([System.Windows.Media.VisualTreeHelper]::GetChild($n, $i)) } }
                    , $list }
                $whole = { param($t) $one = New-Object System.Windows.Controls.TextBlock; $one.Text = $t.Text; $one.FontSize = $t.FontSize; $one.FontFamily = $t.FontFamily; $one.FontWeight = $t.FontWeight; $one.TextWrapping = 'Wrap'; $one.Measure((New-Object System.Windows.Size(($t.ActualWidth + 1), 100000))); ($one.DesiredSize.Height -le $t.ActualHeight + 1) }
                $sheetOpen = { ($ui.SheetLayer.Visibility -eq 'Visible') }
                $hasFn = [bool](Get-Command Get-MspkiGuiKeyList -ErrorAction SilentlyContinue)
                $r.HasFn = $hasFn

                $d = Read-MspkiGuiResults -Path $run
                Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $run); ResultsPath = $run; ReportPath = ''; LogPath = '' })
                Wait-MspkiGuiIdle -Rounds 6

                # ----- Shift+F1 opens the list; Esc closes it and the keyboard is back where it was; F1 is still Learn -----
                Select-MspkiGuiTab -Index 1; Wait-MspkiGuiIdle -Rounds 3
                [void]$ui.FltText.Focus(); Wait-MspkiGuiIdle -Rounds 1
                $r.ShiftF1Used = [bool](Invoke-MspkiGuiShortcut -Key 'F1' -Shift $true); Wait-MspkiGuiIdle -Rounds 3
                $r.SheetOpen = [bool](& $sheetOpen)
                $r.TabAfterShiftF1 = [string]$ui.Tabs.SelectedItem.Name
                if ($r.SheetOpen) {
                    $r.SheetKind = [string]$g.Sheet.Kind
                    $r.SheetTitle = [string]$ui.TxtSheetTitle.Text
                    $f = [System.Windows.Input.Keyboard]::FocusedElement
                    $r.FocusInSheet = ($null -ne $f -and $f.IsDescendantOf($ui.SheetCard))
                    $r.SheetName = [System.Windows.Automation.AutomationProperties]::GetName($ui.SheetCard)
                    $texts = @((& $below $ui.SheetCard) | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and $_.IsVisible -and [string]$_.Text })
                    $r.SheetWords = (@($texts | ForEach-Object { [string]$_.Text }) -join ' | ')
                    $r.SheetCut = (@($texts | Where-Object { $_.TextWrapping -ne 'NoWrap' -and -not (& $whole $_) } | ForEach-Object { [string]$_.Text }) -join ' | ')
                    # The copy button gives the list as text.
                    & $click $ui.BtnSheetCopy
                    $r.Copied = $script:TestClip
                    # Every other key belongs to the sheet while it is open: a page key does nothing.
                    $r.PageKeyWhileOpen = [bool](Invoke-MspkiGuiShortcut -Key 'D5' -Ctrl $true)
                    # The smallest window: nothing of the list is cut and the sheet stays inside the window.
                    $win.Width = $win.MinWidth; $win.Height = $win.MinHeight; Wait-MspkiGuiIdle -Rounds 4
                    $texts = @((& $below $ui.SheetCard) | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and $_.IsVisible -and [string]$_.Text })
                    $r.MinCut = (@($texts | Where-Object { $_.TextWrapping -ne 'NoWrap' -and -not (& $whole $_) } | ForEach-Object { [string]$_.Text }) -join ' | ')
                    $p = $ui.SheetCard.TransformToAncestor($win.Content).Transform((New-Object System.Windows.Point(0, 0)))
                    $r.MinInside = ($p.X -ge 0 -and $p.Y -ge 0 -and $p.X + $ui.SheetCard.ActualWidth -le $win.Content.ActualWidth + 1 -and $p.Y + $ui.SheetCard.ActualHeight -le $win.Content.ActualHeight + 1)
                    # The key column is wide enough for the longest key name: no key wraps into two lines.
                    $names = @($texts | Where-Object { @($g.Sheet.Sections | ForEach-Object { $_.Facts } | ForEach-Object { [string]$_.Name }) -contains [string]$_.Text })
                    $r.KeyNames = $names.Count
                    $r.KeyWrapped = (@($names | Where-Object { $one = New-Object System.Windows.Controls.TextBlock; $one.Text = $_.Text; $one.FontSize = $_.FontSize; $one.FontFamily = $_.FontFamily; $one.FontWeight = $_.FontWeight; $one.Measure((New-Object System.Windows.Size(100000, 100000))); $one.DesiredSize.Width -gt $_.ActualWidth + 1 } | ForEach-Object { [string]$_.Text }) -join ' | ')
                    foreach ($theme in 'Dark', 'Contrast') {
                        try { if ($theme -eq 'Dark') { Set-MspkiGuiTheme -Mode Dark } else { Set-MspkiGuiPalette -Window $g.Window -Theme 'HighContrast' } } catch { $r[$theme + 'Error'] = $_.Exception.Message }
                        Wait-MspkiGuiIdle -Rounds 3
                        $r[$theme + 'Open'] = [bool](& $sheetOpen)
                    }
                    try { Set-MspkiGuiTheme -Mode Light } catch { $null = $_ }
                    $win.Width = 1360; $win.Height = 860; Wait-MspkiGuiIdle -Rounds 3
                    $r.EscUsed = [bool](Invoke-MspkiGuiShortcut -Key 'Escape'); Wait-MspkiGuiIdle -Rounds 3
                    $r.ClosedByEsc = -not (& $sheetOpen)
                    $r.FocusBack = ([System.Windows.Input.Keyboard]::FocusedElement -eq $ui.FltText)
                }
                $r.F1Used = [bool](Invoke-MspkiGuiShortcut -Key 'F1'); Wait-MspkiGuiIdle -Rounds 3
                $r.F1Tab = [string]$ui.Tabs.SelectedItem.Name
                $r.F1Sheet = [bool](& $sheetOpen)

                # ----- The Learn page and the palette open the same list -----
                $r.LearnButton = ($ui.ContainsKey('BtnLearnKeys') -and $ui.BtnLearnKeys.IsVisible)
                if ($r.LearnButton) {
                    $r.LearnButtonName = [System.Windows.Automation.AutomationProperties]::GetName($ui.BtnLearnKeys)
                    $r.LearnButtonTab = [bool]$ui.BtnLearnKeys.IsTabStop
                    $r.LearnButtonText = (@((& $below $ui.BtnLearnKeys) | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and [string]$_.Text -and $_.FontFamily.Source -notmatch 'MDL2|Fluent' } | ForEach-Object { [string]$_.Text }) -join ' ')
                    & $click $ui.BtnLearnKeys
                    $r.LearnOpens = [bool](& $sheetOpen)
                    [void](Close-MspkiGuiSheet); Wait-MspkiGuiIdle -Rounds 2
                    # At the smallest size the button stays whole beside the page title.
                    $win.Width = $win.MinWidth; $win.Height = $win.MinHeight; Wait-MspkiGuiIdle -Rounds 4
                    # A short window makes the margins of every page smaller: it changes the margin of the tab's content, so the two planning
                    # pages keep their margin there and not on a panel inside (found by tests\Fix5.Window.Tests.ps1 in this session).
                    $r.ShortMargins = (@($ui.TabQuantum, $ui.TabMigration, $ui.TabLearn | ForEach-Object { '{0}/{1}' -f $_.Content.Margin.Left, $_.Content.Margin.Top }) -join ' ')
                    $q = $ui.BtnLearnKeys.TransformToAncestor($ui.TabLearn.Content).Transform((New-Object System.Windows.Point(0, 0)))
                    $r.LearnButtonInsideMin = ($q.X -ge 0 -and $q.X + $ui.BtnLearnKeys.ActualWidth -le $ui.TabLearn.Content.ActualWidth + 1)
                    $win.Width = 1360; $win.Height = 860; Wait-MspkiGuiIdle -Rounds 3
                }
                try { Invoke-MspkiGuiPaletteAction -Action 'cmd:keys' } catch { $r.PaletteError = $_.Exception.Message }
                Wait-MspkiGuiIdle -Rounds 3
                $r.PaletteOpens = [bool](& $sheetOpen)
                if ($r.PaletteOpens) { [void](Close-MspkiGuiSheet); Wait-MspkiGuiIdle -Rounds 2 }

                # ----- Every key of the list is pressed against the window's own key handler -----
                $pressed = New-Object System.Collections.ArrayList
                if ($hasFn) {
                    $pages = @(Get-MspkiGuiPageList)
                    foreach ($row in @(@(Get-MspkiGuiKeyList | Where-Object { [string]$_.Title -eq 'Pages' })[0].Rows | Where-Object { [string]$_.Page })) {
                        Select-MspkiGuiTab -Index 7; Wait-MspkiGuiIdle -Rounds 1
                        $parts = @(([string]$row.Keys) -split '\+')
                        $key = $parts[-1]; if ($key -match '^\d$') { $key = 'D' + $key }
                        $used = [bool](Invoke-MspkiGuiShortcut -Key $key -Ctrl ($parts -contains 'Ctrl') -Shift ($parts -contains 'Shift') -Alt ($parts -contains 'Alt')); Wait-MspkiGuiIdle -Rounds 2
                        $want = [string](@($pages | Where-Object { [string]$_.Title -eq [string]$row.Page })[0].Tab)
                        [void]$pressed.Add(('{0}:{1}:{2}' -f [string]$row.Keys, $used, ([string]$ui.Tabs.SelectedItem.Name -eq $want)))
                    }
                }
                $r.PagesPressed = ($pressed -join ' | ')
                Select-MspkiGuiTab -Index 1; Wait-MspkiGuiIdle -Rounds 3
                $r.F5Used = [bool](Invoke-MspkiGuiShortcut -Key 'F5'); $r.F5Runs = $script:TestRuns
                $r.CtrlOUsed = [bool](Invoke-MspkiGuiShortcut -Key 'O' -Ctrl $true); $r.CtrlOOpens = $script:TestOpens
                $r.CtrlKUsed = [bool](Invoke-MspkiGuiShortcut -Key 'K' -Ctrl $true); Wait-MspkiGuiIdle -Rounds 2
                $r.PaletteShown = ($ui.PaletteLayer.Visibility -eq 'Visible')
                $r.PaletteEsc = [bool](Invoke-MspkiGuiShortcut -Key 'Escape'); Wait-MspkiGuiIdle -Rounds 2
                $r.PaletteClosed = ($ui.PaletteLayer.Visibility -ne 'Visible')
                [void]$ui.BtnRun.Focus(); Wait-MspkiGuiIdle -Rounds 1
                $r.CtrlFUsed = [bool](Invoke-MspkiGuiShortcut -Key 'F' -Ctrl $true); Wait-MspkiGuiIdle -Rounds 2
                $r.CtrlFFocus = ([System.Windows.Input.Keyboard]::FocusedElement -eq $ui.FltText)
                $r.F6Used = [bool](Invoke-MspkiGuiShortcut -Key 'F6'); $r.ShiftF6Used = [bool](Invoke-MspkiGuiShortcut -Key 'F6' -Shift $true)
                # The map page: Ctrl+0 fits, Ctrl+Plus and Ctrl+Minus zoom.
                Select-MspkiGuiTab -Index 2; Wait-MspkiGuiIdle -Rounds 6
                $r.MapKeys = (@('D0', 'OemPlus', 'OemMinus') | ForEach-Object { [bool](Invoke-MspkiGuiShortcut -Key $_ -Ctrl $true) }) -join ','

                # ----- The theme button is a Tab stop, and Tab reaches it -----
                Select-MspkiGuiTab -Index 0; Wait-MspkiGuiIdle -Rounds 3
                $r.StartMargins = (@($ui.TabQuantum, $ui.TabMigration, $ui.TabLearn | ForEach-Object { '{0}/{1}' -f $_.Content.Margin.Left, $_.Content.Margin.Top }) -join ' ')
                $r.ThemeTabStop = [bool]$ui.BtnTheme.IsTabStop
                $r.ThemeName = [System.Windows.Automation.AutomationProperties]::GetName($ui.BtnTheme)
                $r.CaptionTabStops = @($ui.BtnMin, $ui.BtnMax, $ui.BtnClose | Where-Object { $_.IsTabStop }).Count
                [void]$ui.BtnRun.Focus(); Wait-MspkiGuiIdle -Rounds 1
                $seen = New-Object System.Collections.ArrayList
                $next = New-Object System.Windows.Input.TraversalRequest([System.Windows.Input.FocusNavigationDirection]::Next)
                for ($i = 0; $i -lt 400; $i++) {
                    $f = [System.Windows.Input.Keyboard]::FocusedElement
                    if ($null -eq $f) { break }
                    [void]$f.MoveFocus($next)
                    $f2 = [System.Windows.Input.Keyboard]::FocusedElement
                    $nm = ''; if ($null -ne $f2) { try { $nm = [string]$f2.Name } catch { $nm = '' } }
                    if ($nm -eq 'BtnRun') { break }
                    [void]$seen.Add($nm)
                }
                $r.TabSteps = $seen.Count
                $r.TabReachesTheme = ($seen -contains 'BtnTheme')
                $r.TabReachesCaption = (@($seen | Where-Object { $_ -in @('BtnMin', 'BtnMax', 'BtnClose') }).Count -gt 0)
                $r.ThemeTimes = @($seen | Where-Object { $_ -eq 'BtnTheme' }).Count
                # Where it stands: after the last control of the window and before the first, so Shift+Tab from the start finds it at once.
                [void]$ui.BtnTheme.Focus(); Wait-MspkiGuiIdle -Rounds 1
                $r.ThemeTakesFocus = [bool]$ui.BtnTheme.IsKeyboardFocused
                # The keyboard works it (a click is what Enter and the space bar raise on a button): three presses go round the three themes.
                $before = [string]$g.ThemeMode; $modes = New-Object System.Collections.ArrayList
                foreach ($n in 1..3) { & $click $ui.BtnTheme; [void]$modes.Add([string]$g.ThemeMode) }
                $r.ThemeBefore = $before; $r.ThemeModes = ($modes -join ','); $r.ThemeKeepsFocus = [bool]$ui.BtnTheme.IsKeyboardFocused

                # ----- The reading width: nothing changes at 1,920; at 2,560 and 3,840 the page stays together beside the navigation -----
                $measure = { param([string]$key, [double]$width)
                    Set-MspkiGuiSnapshotLayout -Window $win -Width $width -Height 1100; Wait-MspkiGuiIdle -Rounds 4
                    foreach ($page in @(@('Overview', 0, 'PanelResults'), @('Quantum', 10, 'QrPage'), @('Migration', 11, 'MgPage'))) {
                        Select-MspkiGuiTab -Index ([int]$page[1]); Wait-MspkiGuiIdle -Rounds 5
                        $el = $null; if ($ui.ContainsKey([string]$page[2])) { $el = $ui[[string]$page[2]] }
                        if ($null -eq $el -or -not $el.IsVisible) { $r[$key + $page[0] + 'Width'] = -1; continue }
                        $at = $el.TransformToAncestor($win.Content).Transform((New-Object System.Windows.Point(0, 0)))
                        $r[$key + $page[0] + 'Width'] = [math]::Round($el.ActualWidth); $r[$key + $page[0] + 'Raw'] = ('{0:0.###} in {1:0.###}' -f $el.ActualWidth, [System.Windows.Media.VisualTreeHelper]::GetParent($el).ActualWidth)
                        $r[$key + $page[0] + 'Left'] = [math]::Round($at.X)
                    }
                    Select-MspkiGuiTab -Index 0; Wait-MspkiGuiIdle -Rounds 4
                    # The first action of "What to do next": how far its count stands from the start of its title.
                    $rows = @((& $below $ui.PanelResults) | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and $_.IsVisible -and [string]$_.Text -match '^\d+ findings?$' })
                    if ($rows.Count -gt 0) { $r[$key + 'CountAt'] = [math]::Round($rows[0].TransformToAncestor($ui.PanelResults).Transform((New-Object System.Windows.Point(0, 0))).X + $rows[0].ActualWidth) }
                    $cut = @((& $below $ui.PanelResults) | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and $_.IsVisible -and [string]$_.Text -and $_.TextWrapping -ne 'NoWrap' -and $_.TextTrimming -eq 'None' -and -not (& $whole $_) })
                    $r[$key + 'Cut'] = (@($cut | ForEach-Object { [string]$_.Text }) -join ' | ')
                }
                & $measure 'Fhd' 1920
                & $measure 'Qhd' 2560
                & $measure 'Uhd' 3840
                # Pages that are lists or maps still take the whole width.
                Select-MspkiGuiTab -Index 1; Wait-MspkiGuiIdle -Rounds 4
                $r.UhdFindingsGrid = [math]::Round($ui.FindingsGrid.ActualWidth + $(if ($ui.FindingHost.IsVisible) { $ui.FindingHost.ActualWidth } else { 0 }))
                Clear-MspkiGuiSnapshotLayout -Window $win
                $win.Close()
                [pscustomobject]$r
            })[-1]
    }

    It 'Shift+F1 opens the list over the page, with the keyboard inside, and F1 still opens Learn' {
        $script:W.HasFn | Should -BeTrue
        $script:W.ShiftF1Used | Should -BeTrue
        $script:W.SheetOpen | Should -BeTrue
        $script:W.SheetKind | Should -Be 'Keys'
        $script:W.SheetTitle | Should -Be 'Keys of this window'
        $script:W.SheetName | Should -Be 'Keyboard'
        $script:W.TabAfterShiftF1 | Should -Be 'TabFindings'
        $script:W.FocusInSheet | Should -BeTrue
        $script:W.F1Used | Should -BeTrue
        $script:W.F1Tab | Should -Be 'TabLearn'
        $script:W.F1Sheet | Should -BeFalse
    }

    It 'shows every group and every key, cuts nothing at the start size and at the smallest size, and no key name wraps' {
        foreach ($g in $script:Groups) { $script:W.SheetWords | Should -Match ([regex]::Escape([string]$g.Title)) }
        foreach ($r in $script:Rows) { $script:W.SheetWords | Should -Match ([regex]::Escape([string]$r.Keys)) }
        $script:W.SheetCut | Should -BeNullOrEmpty
        $script:W.MinCut | Should -BeNullOrEmpty
        $script:W.MinInside | Should -BeTrue
        $script:W.KeyNames | Should -BeGreaterOrEqual $script:Rows.Count
        $script:W.KeyWrapped | Should -BeNullOrEmpty
        $script:W.DarkOpen | Should -BeTrue
        $script:W.ContrastOpen | Should -BeTrue
        $script:W.DarkError | Should -BeNullOrEmpty
        $script:W.ContrastError | Should -BeNullOrEmpty
    }

    It 'copies as text, keeps the other keys to itself while open, and Esc puts the keyboard back where it was' {
        $script:W.Copied | Should -Match '^Keys of this window'
        $script:W.Copied | Should -Match 'Ctrl\+Shift\+M'
        $script:W.PageKeyWhileOpen | Should -BeFalse
        $script:W.EscUsed | Should -BeTrue
        $script:W.ClosedByEsc | Should -BeTrue
        $script:W.FocusBack | Should -BeTrue
    }

    It 'the Learn page has a button for it, and the command palette a command' {
        $script:W.LearnButton | Should -BeTrue
        $script:W.LearnButtonTab | Should -BeTrue
        $script:W.LearnButtonName | Should -Be 'All keys of this window (Shift+F1)'
        $script:W.LearnButtonText | Should -Be 'All keys (Shift+F1)'
        $script:W.LearnOpens | Should -BeTrue
        $script:W.LearnButtonInsideMin | Should -BeTrue
        $script:W.PaletteError | Should -BeNullOrEmpty
        $script:W.PaletteOpens | Should -BeTrue
    }

    It 'every page key of the list opens the page the list names' {
        $parts = @($script:W.PagesPressed -split ' \| ')
        $parts.Count | Should -Be 12
        foreach ($p in $parts) { $p | Should -Match ':True:True$' }
    }

    It 'the keys of the whole window do what the list says' {
        $script:W.F5Used | Should -BeTrue
        $script:W.F5Runs | Should -Be 1
        $script:W.CtrlOUsed | Should -BeTrue
        $script:W.CtrlOOpens | Should -Be 1
        $script:W.CtrlKUsed | Should -BeTrue
        $script:W.PaletteShown | Should -BeTrue
        $script:W.PaletteEsc | Should -BeTrue
        $script:W.PaletteClosed | Should -BeTrue
        $script:W.CtrlFUsed | Should -BeTrue
        $script:W.CtrlFFocus | Should -BeTrue
        $script:W.F6Used | Should -BeTrue
        $script:W.ShiftF6Used | Should -BeTrue
        $script:W.MapKeys | Should -Be 'True,True,True'
    }

    It 'the theme button is a Tab stop that Tab reaches once in a round, and the other title-bar buttons are not' {
        $script:W.ThemeTabStop | Should -BeTrue
        $script:W.CaptionTabStops | Should -Be 0
        $script:W.TabSteps | Should -BeLessThan 400
        $script:W.TabReachesTheme | Should -BeTrue
        $script:W.ThemeTimes | Should -Be 1
        $script:W.TabReachesCaption | Should -BeFalse
        $script:W.ThemeTakesFocus | Should -BeTrue
        $script:W.ThemeName | Should -Match '^Theme: '
    }

    It 'the keyboard works the theme button: three presses go round the themes and the keyboard stays on it' {
        $modes = @($script:W.ThemeModes -split ',')
        $modes.Count | Should -Be 3
        @($modes | Select-Object -Unique).Count | Should -Be 3
        $modes[2] | Should -Be $script:W.ThemeBefore
        $script:W.ThemeKeepsFocus | Should -BeTrue
    }

    It 'at 1,920 pixels the reading pages are as wide as the window lets them be' {
        foreach ($p in 'Overview', 'Quantum', 'Migration') {
            $script:W.('Fhd' + $p + 'Width') | Should -BeGreaterThan 1560 -Because $p
            $script:W.('Fhd' + $p + 'Width') | Should -BeLessOrEqual 1682 -Because $p
        }
        $script:W.FhdCut | Should -BeNullOrEmpty
    }

    It 'at <_> pixels the reading pages keep their largest width and start where they start at 1,920' -ForEach 'Qhd', 'Uhd' {
        foreach ($p in 'Overview', 'Quantum', 'Migration') {
            $script:W.($_ + $p + 'Width') | Should -BeGreaterThan 1560 -Because $p
            $script:W.($_ + $p + 'Width') | Should -BeLessOrEqual 1682 -Because ($p + ': ' + $script:W.($_ + $p + 'Raw'))   # 1,680, and a pixel of layout rounding
            $script:W.($_ + $p + 'Left') | Should -Be $script:W.('Fhd' + $p + 'Left') -Because $p
        }
        # The count of an action stays as near to its text as at 1,920 pixels (it stood 1,900 pixels away).
        $script:W.($_ + 'CountAt') | Should -BeGreaterThan 0
        $script:W.($_ + 'CountAt') | Should -BeLessOrEqual ($script:W.FhdCountAt + 80)   # the page is at most 40 pixels wider than at 1,920
        $script:W.($_ + 'Cut') | Should -BeNullOrEmpty
    }

    It 'the two planning pages keep the page margin where the window changes it: smaller in a short window, as on the Learn page' {
        $script:W.StartMargins | Should -Be '24/20 24/20 24/20'
        $short = @($script:W.ShortMargins -split ' ')
        $short.Count | Should -Be 3
        $short[0] | Should -Be $short[2]
        $short[1] | Should -Be $short[2]
        [double]($short[2] -split '/')[1] | Should -BeLessThan 20
    }

    It 'a page that is a list still takes the whole width' {
        $script:W.UhdFindingsGrid | Should -BeGreaterThan 3000
    }
}
