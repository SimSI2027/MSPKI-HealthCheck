# GUI-7 W-30 (VERIFY-1 V1-29; WCAG 2.2, 3.2.1 On Focus): moving the keyboard focus over the page list never changes the page. The list
# uses manual activation: Enter or Space on the focused item opens its page. Driven in the real window (off-screen) through the WPF
# input manager, so the list's own "selection follows focus" handler runs as it does for a person at the keyboard.
# Fixture: tests\fixtures\demo-results-v2.json (example.test only).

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

    $script:R = Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, (Join-Path $script:FixturePath 'demo-results-v2.json'), $TestDrive) -Script {
        param($folder, $module, $results, $outRoot)
        Import-Module $module -Force
        . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
        Import-MspkiGuiAssembly
        $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $results
        $g = $script:MspkiGui; $ui = $g.Ui
        $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
        Wait-MspkiGuiIdle -Rounds 4
        $tab = { if ($null -ne $ui.Tabs.SelectedItem) { [string]$ui.Tabs.SelectedItem.Name } else { '' } }
        $nav = { if ($null -ne $ui.NavList.SelectedItem) { [string]$ui.NavList.SelectedItem.Tag } else { '' } }
        $focusTag = { $f = [System.Windows.Input.Keyboard]::FocusedElement; if ($f -is [System.Windows.Controls.ListBoxItem]) { [string]$f.Tag } elseif ($null -eq $f) { '' } elseif ($f.Name) { [string]$f.Name } else { $f.GetType().Name } }
        # A key through the input manager: the keyboard becomes the most recent input device and Tab navigation runs, as for a real key.
        $press = {
            param([System.Windows.Input.Key]$k)
            $src = [System.Windows.PresentationSource]::FromVisual($win)
            $e = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $src, 0, $k)
            $e.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
            [void][System.Windows.Input.InputManager]::Current.ProcessInput($e)
            Wait-MspkiGuiIdle -Rounds 2
        }
        $r = [ordered]@{}
        # A WPF list selects the item the focus moves to only when the last input came from a real keyboard (an input report), which a
        # test cannot send. So the test does what the list's own handler does at that moment: while an item takes the keyboard focus, it
        # is selected. On the old window that selection opened the page; now it is taken back.
        foreach ($it in $ui.NavList.Items) { $it.Add_GotKeyboardFocus({ param($s, $e) $script:MspkiGui.Ui.NavList.SelectedItem = $s }) }

        # 1. The path VERIFY-1 drove: Findings on show, the focus on the list as a whole, one Tab.
        $ui.Tabs.SelectedItem = $ui.TabFindings; Wait-MspkiGuiIdle -Rounds 3
        [void][System.Windows.Input.Keyboard]::Focus($ui.NavList); Wait-MspkiGuiIdle -Rounds 2
        $r.T1Before = (& $tab)
        & $press ([System.Windows.Input.Key]::Tab)
        $r.T1Focus = (& $focusTag); $r.T1Tab = (& $tab); $r.T1Nav = (& $nav)
        # The focus landing on another page's item (a longer Tab walk, a screen reader's focus command) does not open that page either.
        [void][System.Windows.Input.Keyboard]::Focus($ui.NavList.Items[0]); Wait-MspkiGuiIdle -Rounds 2
        $r.LandFocus = (& $focusTag); $r.LandTab = (& $tab); $r.LandNav = (& $nav)

        # 2. F6 reaches the list on the item of the page on show; the arrow keys move the focus only.
        $ui.Tabs.SelectedItem = $ui.TabFindings; Wait-MspkiGuiIdle -Rounds 3
        [void][System.Windows.Input.Keyboard]::Focus($ui.FindingsGrid); Wait-MspkiGuiIdle -Rounds 1
        $n = 0; while (-not $ui.NavList.IsKeyboardFocusWithin -and $n -lt 6) { [void](Invoke-MspkiGuiShortcut -Key 'F6' -Ctrl $false -Alt $false -Shift $false); Wait-MspkiGuiIdle -Rounds 2; $n++ }
        $r.F6Focus = (& $focusTag)
        & $press ([System.Windows.Input.Key]::Down)
        $r.DownFocus = (& $focusTag); $r.DownTab = (& $tab); $r.DownNav = (& $nav)
        & $press ([System.Windows.Input.Key]::Down)
        $r.Down2Focus = (& $focusTag); $r.Down2Tab = (& $tab); $r.Down2Nav = (& $nav)

        # 3. Enter opens the focused page; Space does too.
        & $press ([System.Windows.Input.Key]::Return)
        $r.EnterTab = (& $tab); $r.EnterNav = (& $nav); $r.EnterFocus = (& $focusTag)
        & $press ([System.Windows.Input.Key]::Up)
        $r.UpFocus = (& $focusTag); $r.UpTab = (& $tab)
        & $press ([System.Windows.Input.Key]::Space)
        $r.SpaceTab = (& $tab); $r.SpaceNav = (& $nav)

        # 4. Tab leaves the list (one stop) and does not change the page; Shift+Tab is not driven here (the modifier is the real keyboard's).
        $before = (& $tab)
        & $press ([System.Windows.Input.Key]::Tab)
        $r.TabOutInNav = [bool]$ui.NavList.IsKeyboardFocusWithin; $r.TabOutSame = ((& $tab) -eq $before)

        # 5. What is not focus still opens a page: a selection made by code (a click and an assistive tool select the same way), a shortcut.
        $ui.NavList.SelectedIndex = 0; Wait-MspkiGuiIdle -Rounds 2; $r.CodeSelect = (& $tab)
        [void](Invoke-MspkiGuiShortcut -Key 'D2' -Ctrl $true -Alt $false -Shift $false); Wait-MspkiGuiIdle -Rounds 2; $r.Shortcut = (& $tab); $r.ShortcutNav = (& $nav)

        # 6. Each item says how to open it, and only the item of the page on show is a Tab stop.
        $r.Help = (@($ui.NavList.Items | ForEach-Object { [System.Windows.Automation.AutomationProperties]::GetHelpText($_) } | Select-Object -Unique) -join '|')
        $r.TabStops = (@($ui.NavList.Items | Where-Object { $_.IsTabStop } | ForEach-Object { [string]$_.Tag }) -join ',')
        $win.Close()
        [pscustomobject]$r
    }
    if ($env:MSPKI_TEST_DUMP) { [System.IO.File]::WriteAllText((Join-Path $env:MSPKI_TEST_DUMP 'Gui7.PageList.json'), ($script:R | ConvertTo-Json -Depth 4)) }
}

Describe 'GUI-7 W-30: focus alone never changes the page (WCAG 3.2.1)' {
    It 'Tab from the page list keeps the page on show (VERIFY-1 saw Findings turn into Overview)' {
        $R.T1Before | Should -Be 'TabFindings'
        $R.T1Tab | Should -Be 'TabFindings'
        $R.T1Nav | Should -Be 'TabFindings'
    }
    It 'the focus landing on the item of another page does not open it' {
        $R.LandFocus | Should -Be 'TabSummary'
        $R.LandTab | Should -Be 'TabFindings'
        $R.LandNav | Should -Be 'TabFindings'
    }
    It 'F6 puts the focus on the item of the page on show' {
        $R.F6Focus | Should -Be 'TabFindings'
    }
    It 'the arrow keys move the focus and leave the page and its mark alone' {
        $R.DownFocus | Should -Not -Be 'TabFindings'
        $R.Down2Focus | Should -Not -Be $R.DownFocus
        $R.DownTab | Should -Be 'TabFindings'
        $R.Down2Tab | Should -Be 'TabFindings'
        $R.DownNav | Should -Be 'TabFindings'
        $R.Down2Nav | Should -Be 'TabFindings'
    }
    It 'Enter opens the focused page and the focus stays on its item' {
        $R.EnterTab | Should -Be $R.Down2Focus
        $R.EnterNav | Should -Be $R.Down2Focus
        $R.EnterFocus | Should -Be $R.Down2Focus
    }
    It 'Space opens the focused page' {
        $R.UpTab | Should -Be $R.Down2Focus
        $R.SpaceTab | Should -Be $R.UpFocus
        $R.SpaceNav | Should -Be $R.UpFocus
    }
    It 'Tab leaves the list in one step without changing the page' {
        $R.TabOutInNav | Should -BeFalse
        $R.TabOutSame | Should -BeTrue
    }
    It 'a selection made by code and a shortcut still open the page' {
        $R.CodeSelect | Should -Be 'TabSummary'
        $R.Shortcut | Should -Be 'TabFindings'
        $R.ShortcutNav | Should -Be 'TabFindings'
    }
    It 'each item tells a screen reader how to open it; only the page on show is a Tab stop' {
        $R.Help | Should -Be 'Press Enter or Space to open this page.'
        $R.TabStops | Should -Be 'TabFindings'
    }
}
