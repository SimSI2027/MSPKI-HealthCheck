# FIX-3 Part B (REVIEW-GUI-1 D5, D6, D27): what a screen reader and an automation tool get from the window. B1: plain-language names
# (CA column headers, matrix cells, issued rows, the hierarchy row's status). B2: over every page of the window, no accessible name holds
# an engine type name ("System.", "@{", "DataRowView") and no interactive control on show is unnamed. B3: the template chips filter when
# toggled through UI Automation, as with Space. Runs are written to TestDrive only, from the example.test fixture (example names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $folder = Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 400
    $script:Run = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($script:Run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))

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
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
            $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
            & $settle
            $r = [ordered]@{}
            $bad = New-Object System.Collections.ArrayList
            $peerOf = { param($el) [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($el) }
            # Every element on show in the window (the visual tree, visible elements only: realised grid rows, cells and column headers are
            # in it), each checked through its own automation peer, which is what UI Automation reads for it. The item peers of a list or a
            # grid take their name from the realised row or cell, so the row and cell elements are the ones that matter.
            $audit = {
                param([string]$page)
                $win.UpdateLayout(); Wait-MspkiGuiIdle -Rounds 2
                $walk = New-Object System.Collections.Stack; $walk.Push($win)
                $n = 0
                while ($walk.Count -gt 0) {
                    $el = $walk.Pop()
                    if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                    if ($el -is [System.Windows.UIElement]) {
                        $p = & $peerOf $el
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
                $r[('Peers_' + $page)] = $n
            }
            $key = { param([string]$k, [bool]$ctrl = $false) [void](Invoke-MspkiGuiShortcut -Key $k -Ctrl $ctrl -Alt $false -Shift $false); & $settle }

            # --- B2: every page -----------------------------------------------------------------------------------------------------------
            foreach ($k in 1..9) { & $key ('D{0}' -f $k) $true; & $audit ([string]$ui.Tabs.SelectedItem.Name) }
            & $key 'F1'; & $audit 'TabLearn'
            & $key 'D3' $true
            Invoke-MspkiGuiCommand -Name 'pkitpl'; & $settle; & $audit 'TabPki-Templates'
            Invoke-MspkiGuiCommand -Name 'pkiissued'; & $settle; & $audit 'TabPki-Issued'

            # --- B1: the matrix ---------------------------------------------------------------------------------------------------------
            Invoke-MspkiGuiCommand -Name 'pkitpl'; & $settle
            $ui.PkiGrid.UpdateLayout()
            $gp = & $peerOf $ui.PkiGrid
            $r.Headers = @($gp.GetChildren() | Where-Object { $_.GetAutomationControlType() -eq [System.Windows.Automation.Peers.AutomationControlType]::Header } | ForEach-Object { @($_.GetChildren() | ForEach-Object { [string]$_.GetName() }) })
            $rows = @($gp.GetChildren() | Where-Object { $_.GetAutomationControlType() -eq [System.Windows.Automation.Peers.AutomationControlType]::DataItem })
            $r.FirstRowCells = @($rows[0].GetChildren() | ForEach-Object { [string]$_.GetName() })
            # --- B1: the issued rows ----------------------------------------------------------------------------------------------------
            Invoke-MspkiGuiCommand -Name 'pkiissued'; & $settle
            $ui.PkiIssuedGrid.UpdateLayout()
            $ip = & $peerOf $ui.PkiIssuedGrid
            $irows = @($ip.GetChildren() | Where-Object { $_.GetAutomationControlType() -eq [System.Windows.Automation.Peers.AutomationControlType]::DataItem })
            $r.IssuedRowNames = @($irows | Select-Object -First 5 | ForEach-Object { [string]$_.GetName() })
            $r.IssuedFirstSay = [string]$ui.PkiIssuedGrid.Items[0]['Say']
            $r.IssuedCells = @($irows[0].GetChildren() | ForEach-Object { [string]$_.GetName() })
            # A3 on screen: the Status cell's mark of a realised row of each kind (the glyph and its tone).
            $marks = @{}
            foreach ($it in @($ui.PkiIssuedGrid.Items)) {
                $k = [string]$it['Shown']; if ($marks.ContainsKey($k)) { continue }
                $ui.PkiIssuedGrid.ScrollIntoView($it); $ui.PkiIssuedGrid.UpdateLayout()
                $row = $ui.PkiIssuedGrid.ItemContainerGenerator.ContainerFromItem($it)
                if ($null -eq $row) { continue }
                $cell = $ui.PkiIssuedGrid.Columns[$ui.PkiIssuedGrid.Columns.Count - 1].GetCellContent($row)
                $tbs = New-Object System.Collections.ArrayList; $st = New-Object System.Collections.Stack; $st.Push($cell)
                while ($st.Count -gt 0) { $e = $st.Pop(); if ($e -is [System.Windows.Controls.TextBlock]) { [void]$tbs.Add($e) }; for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $i++) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } }
                $glyph = @($tbs | Where-Object { [string]$_.Name -eq 'IssStatusGlyph' })[0]
                if ($null -ne $glyph) { $marks[$k] = '{0:X4}/{1}' -f [int][char]([string]$glyph.Text)[0], [string]$glyph.Tag }
                if ($marks.Count -ge 3) { break }
            }
            $r.IssuedMarks = $marks
            # --- B1 (D27): the hierarchy row's sentence carries its status ------------------------------------------------------------
            Invoke-MspkiGuiCommand -Name 'pkihier'; & $settle
            $r.HierSay = @($ui.PkiHierList.ItemsSource | ForEach-Object { [string]$_.Say })
            $r.HierStatus = @($ui.PkiHierList.ItemsSource | ForEach-Object { [string]$_.ShownPill.Text })

            # --- B3: chips toggled through UI Automation ----------------------------------------------------------------------------------
            Invoke-MspkiGuiCommand -Name 'pkitpl'; & $settle
            $r.ChipStart = [string]$ui.TxtPkiTplShowing.Text
            $tp = (& $peerOf $ui.ChipPkiNone).GetPattern([System.Windows.Automation.Peers.PatternInterface]::Toggle)
            $tp.Toggle(); & $settle
            $r.ChipNoneUia = [string]$ui.TxtPkiTplShowing.Text
            $r.ChipNoneChecked = [bool]$ui.ChipPkiNone.IsChecked
            $r.ChipNoneExpected = [int]$ui.RunPkiNone.Text
            # Toggling the chip that is on leaves it on (as Space does).
            $tp.Toggle(); & $settle
            $r.ChipNoneAgain = [string]$ui.TxtPkiTplShowing.Text
            $r.ChipNoneStillOn = [bool]$ui.ChipPkiNone.IsChecked
            (& $peerOf $ui.ChipPkiAll).GetPattern([System.Windows.Automation.Peers.PatternInterface]::Toggle).Toggle(); & $settle
            $r.ChipAllUia = [string]$ui.TxtPkiTplShowing.Text
            $r.ChipAllOthersOff = (-not $ui.ChipPkiNone.IsChecked)
            # Space on a chip (the keyboard route) gives the same.
            [void]$ui.ChipPkiNone.Focus()
            $src = [System.Windows.PresentationSource]::FromVisual($win)
            foreach ($ev in @([System.Windows.Input.Keyboard]::KeyDownEvent, [System.Windows.Input.Keyboard]::KeyUpEvent)) {
                $e = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $src, 0, [System.Windows.Input.Key]::Space)
                $e.RoutedEvent = $ev; $ui.ChipPkiNone.RaiseEvent($e)
            }
            & $settle
            $r.ChipNoneSpace = [string]$ui.TxtPkiTplShowing.Text

            # --- B4: an issued-certificate tile from the palette ------------------------------------------------------------------------
            & $key 'D1' $true
            $hit = @(Find-MspkiGuiPaletteItem -Query 'expiring 30' -Items $g.PaletteItems)
            $r.PaletteTile = $(if ($hit.Count -gt 0) { [string]$hit[0].Action } else { '' })
            $r.PaletteTpl = [string]@(Find-MspkiGuiPaletteItem -Query 'Example-TLSWebServer' -Items $g.PaletteItems)[0].Action
            Invoke-MspkiGuiPaletteAction -Action 'pki:q:exp30'; & $settle
            $r.PaletteTileTab = [string]$ui.Tabs.SelectedItem.Name
            $r.PaletteTileQuick = [string]$g.PkiIssued.Quick
            $r.PaletteTileChip = [string]$ui.TxtPkiQuick.Text

            $r.Bad = @($bad)
            $win.Close()
            [pscustomobject]$r
        }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument((Join-Path $TestDrive 'out')).AddArgument($script:Run)
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:W = @($out | Where-Object { $_ -isnot [string] })[-1]
    $script:Msg = @($out | Where-Object { $_ -is [string] })
    # The numbers of this run, kept with the test output (never in the repository).
    $script:W | Format-List | Out-String -Width 400 | Write-Host
    # Each kind of hit once, with how many there were (page, control type, class, element name, the start of the name).
    @($script:W.Bad) | ForEach-Object { $p = $_.Split([string[]]@(' | '), [StringSplitOptions]::None); [pscustomobject]@{ Key = ($p[0..3] + $p[5]) -join ' | '; Name = $(if ($p[4].Length -gt 70) { $p[4].Substring(0, 70) } else { $p[4] }) } } |
        Group-Object Key | ForEach-Object { 'BADGROUP x{0}: {1} | {2}' -f $_.Count, $_.Name, $_.Group[0].Name } | Write-Host
}

Describe 'B2: no accessible name in the window holds an engine type name, and no control on show is unnamed' {
    It 'opened without a Windows message box' { $script:Msg.Count | Should -Be 0 }
    It 'walked every page' {
        foreach ($p in 'TabSummary', 'TabFindings', 'TabPki', 'TabMap', 'TabTimeline', 'TabObjects', 'TabServices', 'TabHistory', 'TabLog', 'TabLearn', 'TabPki-Templates', 'TabPki-Issued') {
            $script:W.('Peers_' + $p) | Should -BeGreaterThan 20 -Because $p
        }
    }
    It 'finds no "System.", "@{" or "DataRowView" and no unnamed interactive control' {
        @($script:W.Bad) -join "`n" | Should -BeNullOrEmpty
    }
}

Describe 'B1 (D5, D27): plain-language names' {
    It 'names each CA column header by the CA' {
        @($script:W.Headers) | Should -Contain 'Example-Sub-CA2'
        @($script:W.Headers) | Should -Contain 'Example Issuing CA 01'
        (@($script:W.Headers) -join '|') | Should -Not -Match '@\{'
    }
    It 'names each matrix cell by template, CA and state in words, and an empty cell "not published"' {
        $cells = @($script:W.FirstRowCells)
        ($cells -join '|') | Should -Match ', Example-Sub-CA2: published'
        ($cells -join '|') | Should -Match ', Example Issuing CA (01|02): (not published|published)'
        ($cells -join '|') | Should -Match 'not published'
        ($cells -join '|') | Should -Match 'findings: '
    }
    It 'names each issued row by common name, template and expiry date' {
        $script:W.IssuedRowNames[0] | Should -Be $script:W.IssuedFirstSay
        $script:W.IssuedRowNames[0] | Should -Match '^.+, (template .+|no template), (expires|expired|revoked, valid to) \d{1,2} [A-Z][a-z]{2} \d{4}$'
        (@($script:W.IssuedCells) -join '|') | Should -Match 'Template: |Status: '
    }
    It 'says the status in each hierarchy row''s sentence' {
        $say = @($script:W.HierSay)
        $sub = @($say | Where-Object { $_ -like 'Example-Sub-CA2,*' })[0]
        $sub | Should -Match 'status: '
        $unread = @($say | Where-Object { $_ -like 'Example Issuing CA 02,*' })[0]
        $unread | Should -Match 'status: '
    }
}

Describe 'B3 (D6): the template chips answer UI Automation''s Toggle pattern as they answer Space' {
    It 'filters when a chip is toggled through UI Automation' {
        $script:W.ChipStart | Should -BeLike 'Showing all * templates'
        $script:W.ChipNoneUia | Should -Be ('Showing {0} of {1}' -f $script:W.ChipNoneExpected, ($script:W.ChipStart -replace '^Showing all (\d+) templates$', '$1') + ' templates')
        $script:W.ChipNoneChecked | Should -BeTrue
    }
    It 'keeps the chip that is on when it is toggled again, and All shows all again' {
        $script:W.ChipNoneAgain | Should -Be $script:W.ChipNoneUia
        $script:W.ChipNoneStillOn | Should -BeTrue
        $script:W.ChipAllUia | Should -Be $script:W.ChipStart
        $script:W.ChipAllOthersOff | Should -BeTrue
    }
    It 'gives the same result with Space' {
        $script:W.ChipNoneSpace | Should -Be $script:W.ChipNoneUia
    }
}

Describe 'B4 (D16) in the window: the palette' {
    It 'ranks the template''s own entry first and opens a summary tile''s filter' {
        $script:W.PaletteTpl | Should -Be 'pki:tpl:Example-TLSWebServer'
        $script:W.PaletteTile | Should -Be 'pki:q:exp30'
        $script:W.PaletteTileTab | Should -Be 'TabPki'
        $script:W.PaletteTileQuick | Should -Be 'q:exp30'
        $script:W.PaletteTileChip | Should -Be 'Expire within 30 days of the run'
    }
}

Describe 'A3 (D3) on screen: the Status cell of the issued table' {
    It 'marks an expired and a revoked certificate with the neutral mark, and only an issued one with the green tick' {
        $m = $script:W.IssuedMarks
        $m['Issued'] | Should -Be 'E73E/Good'
        $m['Expired'] | Should -Be 'E711/Neutral'
        $m['Revoked'] | Should -Be 'E711/Neutral'
    }
}
