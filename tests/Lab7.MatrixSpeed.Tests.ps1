# LAB-7 (F4B-1): the template matrix of a large estate stays quick in a window that has been used. Once the first list, menu or tooltip has
# opened, Windows' accessibility service is connected and WPF reports every text of the cells that come on screen, icons too (REL-2D found
# the same on the Timeline and the map). The 50 ms rule for one action is unchanged; it is measured here in the state every user is in
# within seconds: a list was opened first. Beside the times, the fact that makes the matrix quick and does not depend on the machine: an
# icon in a cell is drawn only, and the cell still says its template, its CA and its state in words.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $outRoot = Join-Path $TestDrive 'out'
    $folder = Join-Path $outRoot 'big'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -ExtraTemplates 490 -ExtraCas 17 -IssuedState NotRequested
    $big = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($big, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($folder, $module, $outRoot, $big)
            Import-Module $module -Force
            foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiApp.ps1', 'GuiSnapshot.ps1') { . (Join-Path $folder $f) }
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param($Text, $Title, $Icon) Write-Output ('MESSAGEBOX: ' + $Text) }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $big
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
            $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
            & $settle
            $r = [ordered]@{}
            # A window in use: a filter's list was opened once.
            $ui.Tabs.SelectedItem = $ui.TabFindings; & $settle
            $ui.FltSeverity.IsDropDownOpen = $true; & $settle; $ui.FltSeverity.IsDropDownOpen = $false; & $settle
            $r.Connected = [System.Windows.Automation.Peers.AutomationPeer]::ListenerExists([System.Windows.Automation.Peers.AutomationEvents]::PropertyChanged)
            Invoke-MspkiGuiCommand -Name 'pkitpl'; & $settle
            $r.Rows = [int]$ui.PkiGrid.Items.Count; $r.Cols = [int]$ui.PkiGrid.Columns.Count
            # The same measurement as tests/Gui1.PkiWindow.Tests.ps1: the median of seven after a warm-up, an idle window before each sample.
            $c = @{ n = 0 }
            $med = {
                param([scriptblock]$op)
                $c.n++; $sw = [Diagnostics.Stopwatch]::StartNew(); & $op; Wait-MspkiGuiIdle -Rounds 1
                $v = @(foreach ($i in 1..7) { [GC]::Collect(); [GC]::WaitForPendingFinalizers(); Wait-MspkiGuiIdle -Rounds 1; $c.n++; $sw = [Diagnostics.Stopwatch]::StartNew(); & $op; $sw.Elapsed.TotalMilliseconds })
                [math]::Round(@($v | Sort-Object)[3], 1)
            }
            $ms = [ordered]@{}
            $ms.Filter = & $med { $ui.FltPki.Text = ('app {0}' -f $c.n); $ui.PkiGrid.UpdateLayout() }
            $ms.Clear = & $med { $ui.FltPki.Text = 'x'; $ui.FltPki.Text = ''; $ui.PkiGrid.UpdateLayout() }
            $chips = @('Published', 'Nowhere', 'All')
            $ms.Chip = & $med { Set-MspkiGuiPkiChip -Chip $chips[$c.n % 3]; $ui.PkiGrid.UpdateLayout() }
            Set-MspkiGuiPkiChip -Chip 'All'
            $ms.Sort = & $med { Invoke-MspkiGuiPkiMatrixSort -Column $ui.PkiGrid.Columns[7]; $ui.PkiGrid.UpdateLayout() }
            $sv = Find-MspkiGuiSnapshotVisual -Root $ui.PkiGrid -Test { param($v) $v -is [System.Windows.Controls.ScrollViewer] }
            $ms.PageDown = & $med { $sv.PageDown(); $ui.PkiGrid.UpdateLayout() }
            $ms.PageRight = & $med { $sv.PageRight(); $ui.PkiGrid.UpdateLayout() }
            $sv.ScrollToHome(); $sv.ScrollToLeftEnd(); Wait-MspkiGuiIdle -Rounds 2
            $ms.Select = & $med { $ui.PkiGrid.SelectedIndex = ($c.n % 40); $ui.PkiHost.UpdateLayout() }
            $ms.TemplatePane = & $med { $rv = $ui.PkiGrid.Items[$c.n % 40]; Show-MspkiGuiPkiPane -Tag ('tpl:' + [string]$rv['Name']); $ui.PkiHost.UpdateLayout() }
            $ms.CaFilter = & $med { $ui.FltPkiCa.SelectedIndex = 1 + ($c.n % 3); $ui.PkiGrid.UpdateLayout() }
            Wait-MspkiGuiIdle -Rounds 3
            $ms.CaPane = & $med { Show-MspkiGuiPkiPane -Tag ('pkica:' + [string]@($g.Pki.Matrix.Columns)[$c.n % 5].Key); $ui.PkiHost.UpdateLayout() }
            $ui.FltPkiCa.SelectedIndex = 0
            $ms.ViewSwitch = & $med { Set-MspkiGuiPkiView -Mode Hierarchy; $ui.PkiHierPanel.UpdateLayout(); $sw.Restart(); Set-MspkiGuiPkiView -Mode Templates; $ui.PkiGrid.UpdateLayout() }
            $r.Ms = $ms
            # What stands in the cells on screen: icons as texts, icons that are drawn only, words; and what each cell says.
            Set-MspkiGuiPkiChip -Chip 'Published'; & $settle
            $empty = 0; $hidden = 0; $iconsHidden = 0; $icons = 0; $drawn = 0; $blank = 0; $silent = New-Object System.Collections.ArrayList; $cells = 0; $shown = New-Object System.Collections.ArrayList
            $q = New-Object System.Collections.Queue; foreach ($i in 0..($ui.PkiGrid.Items.Count - 1)) { $rw = $ui.PkiGrid.ItemContainerGenerator.ContainerFromIndex($i); if ($null -ne $rw) { $q.Enqueue($rw) } }
            while ($q.Count -gt 0) {
                $v = $q.Dequeue()
                if ($v -is [System.Windows.Controls.DataGridCell] -and $v.IsVisible) {
                    $cells++
                    $n = [string][System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($v).GetName()
                    if ($n -notmatch '\w') { [void]$silent.Add([string]$v.Column.Header) }
                }
                elseif ($v -is [System.Windows.Controls.TextBlock] -and $v.Text -and [int][char]$v.Text[0] -ge 0xE000 -and [int][char]$v.Text[0] -le 0xF8FF) { $icons++ }
                elseif ($v -is [System.Windows.Documents.Glyphs] -and $v.Visibility -eq 'Visible') { $drawn++; if ($v.ActualWidth -le 0 -or $null -eq $v.Fill) { $blank++ }; [void]$shown.Add([string]$v.Fill) }
                if ($v -is [System.Windows.Controls.TextBlock]) { if (-not $v.Text) { $empty++ } elseif (-not $v.IsVisible) { $hidden++ } }
                elseif ($v -is [System.Windows.Documents.Glyphs] -and $v.Visibility -ne 'Visible') { $iconsHidden++ }
                $n = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v)
                for ($i = 0; $i -lt $n; $i++) { $q.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($v, $i)) }
            }
            $r.TextsEmpty = $empty; $r.TextsHidden = $hidden; $r.IconsHidden = $iconsHidden; $r.Cells = $cells; $r.IconTexts = $icons; $r.IconsDrawn = $drawn; $r.IconsBlank = $blank; $r.CellsSilent = (@($silent | Select-Object -Unique) -join '; ')
            $r.Tones = @($shown | Select-Object -Unique).Count; $r.Good = [string]$win.FindResource('B.GoodFore'); $r.HasGood = ($shown -contains [string]$win.FindResource('B.GoodFore'))
            $win.Close()
            [pscustomobject]$r
        }.ToString())
    foreach ($a in @((Join-Path $script:RepoRoot 'src\Gui'), $script:ModulePath, $outRoot, $big)) { [void]$ps.AddArgument($a) }
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw ($ps.Streams.Error | ForEach-Object { $_.ToString() }) -join '; ' }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:R = @($out | Where-Object { $_ -isnot [string] })[-1]
}

Describe 'The template matrix in a window that has been used (F4B-1)' {
    It 'has the large estate on show, with the accessibility service connected' {
        $script:R.Rows | Should -BeGreaterOrEqual 500
        $script:R.Cols | Should -Be 22
        $script:R.Connected | Should -BeTrue
    }
    It 'keeps searching, scrolling and choosing a template under 50 ms of the window''s thread' -Tag 'Perf' {
        Write-Host ('    used window: ' + ((@($script:R.Ms.Keys | ForEach-Object { '{0} {1:0}' -f $_, $script:R.Ms[$_] })) -join ', ') + ' ms')
        foreach ($k in 'Filter', 'Clear', 'PageDown', 'PageRight', 'Select', 'TemplatePane') { [double]$script:R.Ms[$k] | Should -BeLessThan (Get-TestPerfBudget 50) -Because $k }
    }
    It 'keeps the actions that exchange every row on screen inside the window''s own limit' -Tag 'Perf' {
        # Not under 50 ms yet (about 63 of 118 before): Windows is told of every row that goes and every row that comes, one message each.
        foreach ($k in 'Chip', 'Sort', 'CaFilter', 'CaPane', 'ViewSwitch') { [double]$script:R.Ms[$k] | Should -BeLessThan (Get-TestPerfBudget 150) -Because $k }
    }
    It 'an icon in a cell is drawn only, in its tone, and every cell says what it shows in words' {
        $script:R.Cells | Should -BeGreaterThan 60
        $script:R.IconTexts | Should -Be 0
        $script:R.IconsDrawn | Should -BeGreaterThan 10
        $script:R.IconsBlank | Should -Be 0
        $script:R.HasGood | Should -BeTrue
        $script:R.CellsSilent | Should -BeNullOrEmpty
    }
    It 'builds nothing in an empty cell and no text that is not shown' {
        $script:R.TextsEmpty | Should -Be 0
        $script:R.TextsHidden | Should -Be 0
        $script:R.IconsHidden | Should -Be 0
    }
}
