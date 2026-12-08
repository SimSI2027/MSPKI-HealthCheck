# GUI-7 Priority 3: the screens the window was missing, the window side: the real window, off-screen, with the example.test fixture
# plus a sample watch-list and sample certificates of this computer. The pure side is tests\Gui7.Screens.Tests.ps1.
# "Check again" is tried against a CLOSED port on this computer (127.0.0.1): nothing outside this computer is contacted. Nothing is
# copied to the Windows clipboard (the window's clipboard function is replaced by a recorder in the test's runspace).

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
    # A finding with the D34 words, as the NDES stage writes them (the address is a plain example address).
    $listed = $doc.Findings[0].PSObject.Copy()
    $listed.Id = 'F9801'; $listed.Category = 'NDES'; $listed.Role = 'NDESEndpoint'; $listed.Target = 'ndes01.corp.example.test'; $listed.Status = 'Pass'; $listed.StatusCode = 'OK'; $listed.Confidence = 'Confirmed'
    $listed.Sources = @('AD:Templates', 'User:WatchAddress'); $listed.EntityIds = @()
    $listed.Message = 'NDES on ndes01.corp.example.test answers. Confirmed through an address you listed (http://ndes01.corp.example.test/scep).'
    $doc.Findings = @($doc.Findings) + $listed
    $run = Join-Path $estate 'results.json'
    [System.IO.File]::WriteAllText($run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    $script:SubThumb = [string](@($doc.Inventory.CACertificates | Where-Object { $_.CAName -eq 'Example-Sub-CA2' })[0].Thumbprint)

    # A port on this computer that nothing listens on.
    $l = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, 0); $l.Start(); $script:ClosedPort = [int]$l.LocalEndpoint.Port; $l.Stop()

    $script:OutRoot = Join-Path $TestDrive 'out'
    $script:R = Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $run, $script:OutRoot, $script:SubThumb, $script:ClosedPort) -Script {
        param($folder, $module, $results, $outRoot, $subThumb, $closedPort)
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
        $name = { param($el) [string][System.Windows.Automation.AutomationProperties]::GetName($el) }
        $settingsFile = Join-Path $outRoot 'gui-settings.json'
        $savedList = { if (Test-Path -LiteralPath $settingsFile) { @((ConvertFrom-Json ([System.IO.File]::ReadAllText($settingsFile))).WatchAddresses) } else { @() } }

        # --- 3b: a results file opened from disk: the read-only bar over every page ---
        $r.BarShown = ($ui.ReadOnlyBar.Visibility -eq 'Visible' -and $ui.ReadOnlyBar.IsVisible)
        $r.BarTitle = [string]$ui.TxtReadOnlyTitle.Text
        $r.BarWhen = [string]$ui.TxtReadOnlyWhen.Text
        $r.BarWhenShown = [bool]$ui.TxtReadOnlyWhen.IsVisible
        $r.BarName = & $name $ui.ReadOnlyBar
        $r.BarHeight = [double]$ui.ReadOnlyBar.ActualHeight
        $r.PageTop = [double]$ui.TabFindings.Content.Margin.Top
        $r.BarText = [string]$ui.TxtReadOnlyText.Text
        $r.BarButton = & $name $ui.BtnReadOnlyRun
        $r.BarButtonTab = [bool]$ui.BtnReadOnlyRun.IsTabStop
        $r.OldNoteButton = [string]$ui.BtnNoteRun.Visibility
        $r.OverviewNote = [string]$ui.TxtNote.Text
        [void](Invoke-MspkiGuiShortcut -Key 'D2' -Ctrl $true -Alt $false -Shift $false); & $settle
        $r.BarOnFindings = [bool]$ui.ReadOnlyBar.IsVisible

        # --- 3c: the D34 card in the details of the finding ---
        Show-MspkiGuiFinding -Id 'F9801'; & $settle
        $c = $ui.FindingHost.Content
        $r.ListedShown = [bool]$c.HasListed
        $r.ListedTitle = [string]$c.Listed.Title
        $link = Find-MspkiGuiSnapshotVisual -Root $ui.FindingHost -Test { param($v) $v -is [System.Windows.Controls.Button] -and [string]$v.Tag -eq 'watchlist:' -and $v.IsVisible }
        $r.ListedLink = ($null -ne $link)
        $steps = 0
        if ($null -ne $link) { $panel = [System.Windows.Media.VisualTreeHelper]::GetParent($link); foreach ($ch in @($panel.Children)) { if ($ch -is [System.Windows.Controls.ItemsControl] -and $ch.IsVisible) { $steps = [int]$ch.Items.Count } } }
        $r.ListedSteps = $steps
        Invoke-MspkiGuiPaneCommand -HostName 'FindingHost' -Tag 'watchlist:'; & $settle
        $r.LinkTab = ([object]::ReferenceEquals($ui.Tabs.SelectedItem, $ui.TabPki))
        $r.LinkMode = Get-MspkiGuiPkiMode

        # --- 3a: the watch-list ---
        $r.WatchPanel = [bool]$ui.PkiWatchPanel.IsVisible
        $r.WatchRows = @($ui.PkiWatchList.Items).Count
        $r.WatchSummary = [string]$ui.TxtPkiWatchSummary.Text
        $r.SegmentNames = @($ui.RbPkiWatch, $ui.RbPkiLocal | ForEach-Object { & $name $_ })
        # A row of the run that is not on the user's list: details, "Add to my list", no "Check again".
        $ui.PkiWatchList.SelectedIndex = 0; & $settle
        $p = $ui.PkiHost.Content
        $r.PaneSub = [string]$p.Sub; $r.PaneTitle = [string]$p.Title
        $r.PaneSections = @($p.Sections | ForEach-Object { [string]$_.Title })
        $r.RunRowKeep = [bool]$ui.BtnPkiWatchKeep.IsVisible
        $r.RunRowCheck = [bool]$ui.BtnPkiWatchCheck.IsEnabled
        $r.RunRowRemove = [bool]$ui.BtnPkiWatchRemove.IsEnabled
        $ui.BtnPkiWatchKeep.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); & $settle
        $r.KeptList = @($g.Settings.WatchAddresses)
        $r.KeptFile = @(& $savedList)
        $r.KeptRowSaved = [bool]$ui.PkiWatchList.SelectedItem.Saved
        $r.KeptRows = @($ui.PkiWatchList.Items).Count
        # The box: an address with a password is refused, cleared and never kept.
        $ui.TxtPkiWatchAdd.Text = 'https://operator:Secret-123@portal.corp.example.test/'
        $ui.BtnPkiWatchAdd.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); & $settle
        $r.SecretMsg = [string]$ui.TxtPkiWatchMsg.Text
        $r.SecretMsgShown = [bool]$ui.TxtPkiWatchMsg.IsVisible
        $r.SecretBox = [string]$ui.TxtPkiWatchAdd.Text
        $r.SecretKept = ((@($g.Settings.WatchAddresses) -join ' ') + ' ' + $(if (Test-Path -LiteralPath $settingsFile) { [System.IO.File]::ReadAllText($settingsFile) } else { '' })) -match 'Secret-123|operator'
        # Another scheme: refused, the text stays to be corrected.
        $ui.TxtPkiWatchAdd.Text = 'ftp://files.corp.example.test/'
        $ui.BtnPkiWatchAdd.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); & $settle
        $r.SchemeMsg = [string]$ui.TxtPkiWatchMsg.Text
        $r.SchemeBox = [string]$ui.TxtPkiWatchAdd.Text
        # A good address: added, selected, saved; "Check again" is on.
        $addr = '127.0.0.1:{0}' -f $closedPort
        $ui.TxtPkiWatchAdd.Text = $addr
        $ui.BtnPkiWatchAdd.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); & $settle
        $r.AddedMsgShown = [bool]$ui.TxtPkiWatchMsg.IsVisible
        $r.AddedBox = [string]$ui.TxtPkiWatchAdd.Text
        $r.AddedSelected = $(if ($null -ne $ui.PkiWatchList.SelectedItem) { [string]$ui.PkiWatchList.SelectedItem.Address } else { '' })
        $r.AddedPill = $(if ($null -ne $ui.PkiWatchList.SelectedItem) { [string]$ui.PkiWatchList.SelectedItem.StatusPill.Text } else { '' })
        $r.AddedFile = @(& $savedList)
        $r.AddedCheck = [bool]$ui.BtnPkiWatchCheck.IsEnabled
        $r.RunExtraWatch = @((Get-MspkiGuiRunExtra)['WatchAddress'])
        # "Skip network" on: nothing is contacted.
        $ui.ChkSkipNetwork.IsChecked = $true
        $r.SkipStarted = [bool](Start-MspkiGuiWatchCheck)
        $ui.ChkSkipNetwork.IsChecked = $false
        # "Check again": one address, in the background; the findings and the score on show do not change.
        $findingsBefore = @($g.Data.Findings).Count; $scoreBefore = [string]$ui.TxtScore.Text
        $r.CheckStarted = [bool](Start-MspkiGuiWatchCheck)
        $r.BusyKey = [string]$g.WatchBusyKey
        $r.BusyButton = [bool]$ui.BtnPkiWatchCheck.IsEnabled
        # A counted wait (at least 60 s), not a clock: nothing in this file measures a time (tests\TestQuality.Tests.ps1 reads every
        # value of a block that holds a clock as a timed one).
        $waitRounds = 0
        while ($null -ne $g.WatchCheck -and $waitRounds -lt 1200) { Wait-MspkiGuiIdle -Rounds 1; Start-Sleep -Milliseconds 50; $waitRounds++ }
        & $settle
        $r.CheckEnded = ($null -eq $g.WatchCheck)
        $row = $ui.PkiWatchList.SelectedItem
        $r.CheckedRow = $(if ($null -ne $row) { [string]$row.Checked } else { '' })
        $r.CheckedPill = $(if ($null -ne $row) { [string]$row.StatusPill.Text } else { '' })
        $r.CheckedWhen = $(if ($null -ne $row) { [string]$row.When } else { '' })
        $r.CheckedNote = [string]$ui.PkiHost.Content.Note
        $r.FindingsSame = (@($g.Data.Findings).Count -eq $findingsBefore -and [string]$ui.TxtScore.Text -eq $scoreBefore)
        $r.CheckAgainOn = [bool]$ui.BtnPkiWatchCheck.IsEnabled
        # Copy the details.
        $script:Clip.Clear()
        $ui.BtnPkiWatchCopy.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); & $settle
        $r.WatchCopy = $(if ($script:Clip.Count -gt 0) { [string]$script:Clip[0] } else { '' })
        # Remove: the row leaves the list and the file.
        $r.Removed = [bool](Remove-MspkiGuiWatchEntry); & $settle
        $r.RemovedList = @($g.Settings.WatchAddresses)
        $r.RemovedFile = @(& $savedList)

        # --- 3d: this computer's certificates ---
        Set-MspkiGuiPkiView -Mode Local; & $settle
        $r.LocalPanel = [bool]$ui.PkiLocalPanel.IsVisible
        $r.LocalRows = @($ui.PkiLocalList.Items).Count
        $r.LocalSummary = [string]$ui.TxtPkiLocalSummary.Text
        $r.LocalHint = [string]$ui.PkiHost.Content.Text
        $ui.PkiLocalList.SelectedIndex = 0; & $settle
        $r.LocalPaneSub = [string]$ui.PkiHost.Content.Sub
        $r.LocalPaneTitle = [string]$ui.PkiHost.Content.Title
        $r.LocalCopyOn = [bool]$ui.BtnPkiLocalCopy.IsEnabled

        # --- 3e: the CA certificate sheet (from the CA's pane), Esc closes it and the keyboard goes back ---
        Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
        [void]$ui.RbPkiHier.Focus(); Wait-MspkiGuiIdle -Rounds 2
        Invoke-MspkiGuiPkiPaneCommand -Tag ('pkicert:' + $subThumb); & $settle
        $r.CertSheet = [bool]$ui.SheetLayer.IsVisible
        $r.CertTitle = [string]$ui.TxtSheetTitle.Text
        $r.CertKind = [string]$g.Sheet.Kind
        $f = [System.Windows.Input.Keyboard]::FocusedElement
        $inside = $false; $q = $f; while ($null -ne $q) { if ([object]::ReferenceEquals($q, $ui.SheetCard)) { $inside = $true; break }; $q = [System.Windows.Media.VisualTreeHelper]::GetParent($q) }
        $r.CertFocusInside = $inside
        $r.CertPrimary = [bool]$ui.BtnSheetPrimary.IsVisible
        $script:Clip.Clear()
        Invoke-MspkiGuiSheetAction -What Copy
        $r.CertCopy = $(if ($script:Clip.Count -gt 0) { [string]$script:Clip[0] } else { '' })
        $r.CertStatus = [string]$ui.TxtSheetStatus.Text
        $r.EscUsed = [bool](Invoke-MspkiGuiShortcut -Key 'Escape' -Ctrl $false -Alt $false -Shift $false); & $settle
        $r.CertClosed = (-not $ui.SheetLayer.IsVisible)
        $r.FocusBack = [object]::ReferenceEquals([System.Windows.Input.Keyboard]::FocusedElement, $ui.RbPkiHier)
        Invoke-MspkiGuiPkiPaneCommand -Tag 'pkicert:NO-SUCH-CERTIFICATE'; & $settle
        $r.NoCertSheet = [bool]$ui.SheetLayer.IsVisible

        # --- 3f: the thresholds ---
        $r.ThresholdSummary0 = [string]$ui.TxtThresholdSummary.Text
        $r.ThresholdButton = & $name $ui.BtnThresholds
        [void](Open-MspkiGuiThresholdSheet); & $settle
        $boxes = @(Get-MspkiGuiSheetBox)
        $r.Boxes = $boxes.Count
        $r.BoxNames = @($boxes | ForEach-Object { & $name $_ } | Where-Object { $_ }).Count
        $r.FirstBoxFocused = ($boxes.Count -gt 0 -and [object]::ReferenceEquals([System.Windows.Input.Keyboard]::FocusedElement, $boxes[0]))
        $r.PrimaryText = [string]$g.Sheet.PrimaryText
        $boxes[0].Text = 'abc'; Wait-MspkiGuiIdle -Rounds 2
        Invoke-MspkiGuiSheetAction -What Primary; & $settle
        $r.BadStillOpen = [bool]$ui.SheetLayer.IsVisible
        $r.BadStatus = [string]$ui.TxtSheetStatus.Text
        $r.BadTaken = $g.Thresholds.Count
        $r.BadMarked = [bool](@($g.Sheet.Fields)[0].HasError)
        $r.BadKeptText = [string](@($g.Sheet.Fields)[0].Text)
        $boxes = @(Get-MspkiGuiSheetBox)
        $boxes[0].Text = '200'; Wait-MspkiGuiIdle -Rounds 2
        Invoke-MspkiGuiSheetAction -What Primary; & $settle
        $r.GoodClosed = (-not $ui.SheetLayer.IsVisible)
        $r.GoodValue = [int]$g.Thresholds['IssuingCaWarningDays']
        $r.ThresholdSummary1 = [string]$ui.TxtThresholdSummary.Text
        $extra = Get-MspkiGuiRunExtra
        $r.RunExtraKeys = @($extra.Keys | Sort-Object)
        $r.RunExtraValue = $extra['IssuingCaWarningDays']
        # Back to the defaults.
        [void](Open-MspkiGuiThresholdSheet); & $settle
        $r.ReopenText = [string](@($g.Sheet.Fields)[0].Text)
        Invoke-MspkiGuiSheetAction -What Second; & $settle
        $r.DefaultText = [string](@($g.Sheet.Fields)[0].Text)
        Invoke-MspkiGuiSheetAction -What Primary; & $settle
        $r.DefaultExtra = @((Get-MspkiGuiRunExtra).Keys | Where-Object { $_ -ne 'WatchAddress' }).Count
        $r.ThresholdSummary2 = [string]$ui.TxtThresholdSummary.Text
        # The thresholds the run on show used: to read.
        [void](Open-MspkiGuiThresholdSheet -OfRun); & $settle
        $r.RunSheetReadOnly = [bool]$g.Sheet.ReadOnly
        $r.RunSheetBoxes = @(Get-MspkiGuiSheetBox).Count
        $r.RunSheetPrimary = [bool]$ui.BtnSheetPrimary.IsVisible
        [void](Close-MspkiGuiSheet)

        # --- 3g: which right unlocks which check ---
        $r.RightsLink = & $name $ui.BtnRights
        [void](Open-MspkiGuiRightsSheet); & $settle
        $r.RightsKind = [string]$g.Sheet.Kind
        $r.RightsRows = @($g.Sheet.Rights).Count
        $r.RightsTitle = [string]$ui.TxtSheetTitle.Text
        $r.RightsRunShown = @($g.Sheet.Rights | Where-Object { $_.HasRun }).Count
        # Both badges of the first row are really drawn (who is expected to complete it; what happened in this run).
        $firstRun = [string]@($g.Sheet.Rights)[0].RunPill.Text
        $drawn = Find-MspkiGuiSnapshotVisual -Root $ui.SheetCard -Test { param($v) $v -is [System.Windows.Controls.TextBlock] -and $v.IsVisible -and $v.Text -eq $firstRun -and $v.FontWeight -eq [System.Windows.FontWeights]::SemiBold }.GetNewClosure()
        $r.RightsRunBadge = ($null -ne $drawn)
        [void](Close-MspkiGuiSheet)

        # --- The palette reaches the new screens ---
        $avail = Get-MspkiGuiCommandAvailability
        $r.PaletteOn = @('watchlist', 'localcerts', 'thresholds', 'runthresholds', 'rights' | Where-Object { [bool]$avail[$_] })
        Invoke-MspkiGuiCommand -Name 'rights'; & $settle
        $r.PaletteRights = ([bool]$ui.SheetLayer.IsVisible -and [string]$g.Sheet.Kind -eq 'Rights')
        [void](Close-MspkiGuiSheet)

        # --- The six views fit at the minimum window size ---
        $min = Get-MspkiGuiSnapshotMinimumSize -Window $win
        Set-MspkiGuiSnapshotLayout -Window $win -Width $min.Width -Height $min.Height; & $settle
        Show-MspkiGuiWatchList; & $settle
        $cut = New-Object System.Collections.ArrayList
        foreach ($rb in @($ui.RbPkiHier, $ui.RbPkiTpl, $ui.RbPkiIssued, $ui.RbPkiAddr, $ui.RbPkiWatch, $ui.RbPkiLocal)) {
            $pt = $rb.TranslatePoint((New-Object System.Windows.Point($rb.ActualWidth, $rb.ActualHeight)), $win)
            if (-not $rb.IsVisible -or $pt.X -gt $win.ActualWidth + 0.5 -or $rb.ActualWidth -lt 40) { [void]$cut.Add($rb.Name) }
        }
        $r.MinCut = @($cut)
        $r.MinAddVisible = ($ui.TxtPkiWatchAdd.IsVisible -and $ui.BtnPkiWatchAdd.IsVisible -and $ui.TxtPkiWatchAdd.ActualWidth -ge 120)
        # The bar at the minimum size: one line, with its sentence and its link whole.
        $r.MinBarHeight = [double]$ui.ReadOnlyBar.ActualHeight
        $r.MinBarTextWhole = ($ui.TxtReadOnlyText.IsVisible -and ($ui.TxtReadOnlyText.TranslatePoint((New-Object System.Windows.Point($ui.TxtReadOnlyText.ActualWidth, 0)), $ui.ReadOnlyBar).X -le $ui.BtnReadOnlyRun.TranslatePoint((New-Object System.Windows.Point(0, 0)), $ui.ReadOnlyBar).X))
        $r.MinBarRun = [bool]$ui.BtnReadOnlyRun.IsVisible
        Clear-MspkiGuiSnapshotLayout -Window $win; & $settle

        # --- A live run: no bar ---
        $d = Read-MspkiGuiResults -Path $results
        $live = [pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $results); ResultsPath = $results; ReportPath = '' }
        Show-MspkiGuiRunResult -Result $live; & $settle
        $r.LiveBar = [bool]$ui.ReadOnlyBar.IsVisible
        $r.LivePageTop = [double]$ui.TabFindings.Content.Margin.Top

        # --- No results on show: the watch-list still works (the user's list), "This computer" says what it needs ---
        [void](Add-MspkiGuiWatchEntry -Address 'intranet.corp.example.test')
        Clear-MspkiGuiResult; & $settle
        $r.ClearedBar = [bool]$ui.ReadOnlyBar.IsVisible
        Show-MspkiGuiWatchList; & $settle
        $r.EmptyWatchPanel = [bool]$ui.PkiWatchPanel.IsVisible
        $r.EmptyWatchRows = @($ui.PkiWatchList.Items | ForEach-Object { [string]$_.StatusPill.Text })
        $r.EmptyWatchFocus = [object]::ReferenceEquals([System.Windows.Input.Keyboard]::FocusedElement, $ui.PkiWatchList) -or ([System.Windows.Input.Keyboard]::FocusedElement -is [System.Windows.Controls.ListBoxItem])
        $avail = Get-MspkiGuiCommandAvailability
        $r.EmptyPalette = ('watchlist={0} rights={1} runthresholds={2}' -f [bool]$avail['watchlist'], [bool]$avail['rights'], [bool]$avail['runthresholds'])
        [void](Open-MspkiGuiRightsSheet); & $settle
        $r.EmptyRightsRows = @($g.Sheet.Rights).Count
        $r.EmptyRightsRun = @($g.Sheet.Rights | Where-Object { $_.HasRun }).Count
        [void](Close-MspkiGuiSheet)

        $win.Close()
        Stop-MspkiGuiWatchCheck
        [pscustomobject]$r
    } | Select-Object -Last 1
}

Describe 'A results file opened from disk (D27, D28): the read-only bar' {
    It 'stays over every page and says in one plain line why fix scripts are off' {
        $script:R.BarShown | Should -BeTrue
        $script:R.BarOnFindings | Should -BeTrue
        $script:R.BarTitle | Should -Be 'Read-only report.'
        $script:R.BarWhen | Should -Match '^An earlier run from .+, opened from a file\.$'
        $script:R.BarWhenShown | Should -BeTrue -Because 'a 1360 px window has room for it'
        $script:R.BarName | Should -Match '^Read-only report\. An earlier run from .+ Fix scripts are off'
        $script:R.BarText | Should -Be 'Fix scripts are off, because they are offered only for a check run in this window on this computer.'
    }
    It 'offers "Run the check now" by keyboard, once (the Overview note has no second button)' {
        $script:R.BarButton | Should -Be 'Run the check now'
        $script:R.BarButtonTab | Should -BeTrue
        $script:R.OldNoteButton | Should -Be 'Collapsed'
        $script:R.OverviewNote | Should -Match '^Earlier run'
        $script:R.OverviewNote | Should -Not -Match 'fix script'
    }
    It 'is one slim line at the minimum window size (two at most with the date, where there is room), so that a page loses little' {
        $script:R.BarHeight | Should -BeLessOrEqual 46
        $script:R.MinBarHeight | Should -BeLessOrEqual 30
        $script:R.MinBarTextWhole | Should -BeTrue
        $script:R.MinBarRun | Should -BeTrue
        $script:R.PageTop | Should -Be 10 -Because 'the pages give back margin while the bar shows'
        $script:R.LivePageTop | Should -Be 20 -Because 'a live run has no bar and the standard margin'
    }
    It 'is not shown for a run of this window, or when nothing is on show' {
        $script:R.LiveBar | Should -BeFalse
        $script:R.ClearedBar | Should -BeFalse
    }
}

Describe '"Confirmed through an address you listed" (D34) in the finding''s details' {
    It 'shows the card with the three steps and a link to the watch-list' {
        $script:R.ListedShown | Should -BeTrue
        $script:R.ListedTitle | Should -Be 'Confirmed through an address you listed'
        $script:R.ListedLink | Should -BeTrue
        $script:R.ListedSteps | Should -Be 3
    }
    It 'the link opens "CAs and templates" on the Watch-list view' {
        $script:R.LinkTab | Should -BeTrue
        $script:R.LinkMode | Should -Be 'Watch'
    }
}

Describe 'Watch-list in the window' {
    It 'is a view of "CAs and templates" with a name for a screen reader, and lists what the run on show holds' {
        $script:R.SegmentNames | Should -Be @('View: Watch-list', 'View: This computer')
        $script:R.WatchPanel | Should -BeTrue
        $script:R.WatchRows | Should -Be 4
        $script:R.WatchSummary | Should -Match '4 addresses'
    }
    It 'shows the certificate of the selected address in the details pane' {
        $script:R.PaneSub | Should -Be 'Watch'
        $script:R.PaneSections | Should -Contain 'The certificate this address presents'
        $script:R.PaneSections | Should -Contain 'Issuer chain and expiry against the thresholds'
        $script:R.PaneSections | Should -Contain 'Checked from this computer'
    }
    It 'offers "Add to my list" for an address of the run, and saves the list' {
        $script:R.RunRowKeep | Should -BeTrue
        $script:R.RunRowCheck | Should -BeFalse
        $script:R.RunRowRemove | Should -BeFalse
        @($script:R.KeptList).Count | Should -Be 1
        @($script:R.KeptFile) | Should -Be @($script:R.KeptList)
        $script:R.KeptRowSaved | Should -BeTrue
        $script:R.KeptRows | Should -Be 4 -Because 'the address is listed once'
    }
    It 'refuses an address with a password: says why, clears the box, keeps nothing' {
        $script:R.SecretMsgShown | Should -BeTrue
        $script:R.SecretMsg | Should -Match 'user name or password'
        $script:R.SecretMsg | Should -Not -Match 'Secret-123|operator'
        $script:R.SecretBox | Should -Be ''
        $script:R.SecretKept | Should -BeFalse
    }
    It 'refuses another scheme and leaves the text to be corrected' {
        $script:R.SchemeMsg | Should -Match 'Only TLS addresses are watched'
        $script:R.SchemeBox | Should -Be 'ftp://files.corp.example.test/'
    }
    It 'adds a good address: selected, saved, "Not checked yet", and part of the next run' {
        $script:R.AddedMsgShown | Should -BeFalse
        $script:R.AddedBox | Should -Be ''
        $script:R.AddedSelected | Should -Be ('127.0.0.1:{0}' -f $script:ClosedPort)
        $script:R.AddedPill | Should -Be 'Not checked yet'
        @($script:R.AddedFile).Count | Should -Be 2
        $script:R.AddedCheck | Should -BeTrue
        @($script:R.RunExtraWatch) | Should -Contain ('127.0.0.1:{0}' -f $script:ClosedPort)
    }
    It 'contacts nothing while "Skip network" is on' {
        $script:R.SkipStarted | Should -BeFalse
    }
    It '"Check again" reads one address in the background and never changes the findings or the score on show' {
        $script:R.CheckStarted | Should -BeTrue
        $script:R.BusyKey | Should -Be ('127.0.0.1:{0}' -f $script:ClosedPort)
        $script:R.BusyButton | Should -BeFalse -Because 'one check at a time'
        $script:R.CheckEnded | Should -BeTrue
        $script:R.CheckedRow | Should -Be 'Now'
        $script:R.CheckedPill | Should -Be 'Could not read'
        $script:R.CheckedWhen | Should -Match '^Checked again at \d\d:\d\d$'
        $script:R.CheckedNote | Should -Match 'findings and the score of the run on show are not changed'
        $script:R.FindingsSame | Should -BeTrue
        $script:R.CheckAgainOn | Should -BeTrue
    }
    It 'copies the details and removes an address from the list and the file' {
        $script:R.WatchCopy | Should -Match ('^127\.0\.0\.1:{0}' -f $script:ClosedPort)
        $script:R.Removed | Should -BeTrue
        @($script:R.RemovedList).Count | Should -Be 1
        @($script:R.RemovedFile) | Should -Be @($script:R.RemovedList)
    }
    It 'works before any results are on show' {
        $script:R.EmptyWatchPanel | Should -BeTrue
        @($script:R.EmptyWatchRows) | Should -Be @('Not checked yet', 'Not checked yet')
        $script:R.EmptyWatchFocus | Should -BeTrue
    }
    It 'keeps every view and the "Add" box in reach at the minimum window size' {
        @($script:R.MinCut).Count | Should -Be 0 -Because ('cut: ' + (@($script:R.MinCut) -join ', '))
        $script:R.MinAddVisible | Should -BeTrue
    }
}

Describe 'This computer''s certificates in the window' {
    It 'lists them and shows one in the details pane' {
        $script:R.LocalPanel | Should -BeTrue
        $script:R.LocalRows | Should -Be 4
        $script:R.LocalSummary | Should -Match '4 certificates'
        $script:R.LocalHint | Should -Match 'Select a certificate'
        $script:R.LocalPaneSub | Should -Be 'Local'
        $script:R.LocalPaneTitle | Should -Be 'ws01-old.corp.example.test'
        $script:R.LocalCopyOn | Should -BeTrue
    }
}

Describe 'The CA certificate sheet in the window' {
    It 'opens from the CA''s pane with the keyboard inside it, and copies as text' {
        $script:R.CertSheet | Should -BeTrue
        $script:R.CertKind | Should -Be 'CaCert'
        $script:R.CertTitle | Should -Match 'Example-Sub-CA2'
        $script:R.CertFocusInside | Should -BeTrue
        $script:R.CertPrimary | Should -BeFalse
        $script:R.CertCopy | Should -Match 'CA certificate: Example-Sub-CA2'
        $script:R.CertStatus | Should -Be 'Copied to the clipboard.'
    }
    It 'closes with Esc and puts the keyboard back where it was' {
        $script:R.EscUsed | Should -BeTrue
        $script:R.CertClosed | Should -BeTrue
        $script:R.FocusBack | Should -BeTrue
    }
    It 'does not open for a certificate the run does not hold' {
        $script:R.NoCertSheet | Should -BeFalse
    }
}

Describe 'Threshold options in the window' {
    It 'opens from the run options with nine named boxes and the keyboard in the first' {
        $script:R.ThresholdButton | Should -Match 'thresholds'
        $script:R.ThresholdSummary0 | Should -Match '^Defaults'
        $script:R.Boxes | Should -Be 9
        $script:R.BoxNames | Should -Be 9
        $script:R.FirstBoxFocused | Should -BeTrue
        $script:R.PrimaryText | Should -Be 'Use these values'
    }
    It 'takes nothing while a value is wrong: the sheet stays, the value is marked and kept as typed' {
        $script:R.BadStillOpen | Should -BeTrue
        $script:R.BadStatus | Should -Match 'Nothing was taken: 1 value needs a correction'
        $script:R.BadTaken | Should -Be 0
        $script:R.BadMarked | Should -BeTrue
        $script:R.BadKeptText | Should -Be 'abc'
    }
    It 'uses a good value for the next run of this window and says so in the run options' {
        $script:R.GoodClosed | Should -BeTrue
        $script:R.GoodValue | Should -Be 200
        $script:R.ThresholdSummary1 | Should -Match '1 changed for this window: issuing CA certificate: warn 200'
        @($script:R.RunExtraKeys) | Should -Contain 'IssuingCaWarningDays'
        $script:R.RunExtraValue | Should -Be 200
        $script:R.ReopenText | Should -Be '200'
    }
    It 'goes back to the defaults, which a run then gets without any parameter' {
        $script:R.DefaultText | Should -Be '180'
        $script:R.DefaultExtra | Should -Be 0
        $script:R.ThresholdSummary2 | Should -Match '^Defaults'
    }
    It 'shows the thresholds of the run on show to read only' {
        $script:R.RunSheetReadOnly | Should -BeTrue
        $script:R.RunSheetBoxes | Should -Be 0
        $script:R.RunSheetPrimary | Should -BeFalse
    }
}

Describe 'Which right unlocks which check, in the window' {
    It 'opens from the Overview and from the palette, one row per check, with what happened in the run' {
        $script:R.RightsLink | Should -Be 'Which right unlocks which check'
        $script:R.RightsKind | Should -Be 'Rights'
        $script:R.RightsRows | Should -Be 21
        $script:R.RightsTitle | Should -Be 'Which right unlocks which check'
        $script:R.RightsRunShown | Should -Be 21
        $script:R.RightsRunBadge | Should -BeTrue -Because 'the badge of the run is drawn, not only in the model'
        @($script:R.PaletteOn) | Should -Be @('watchlist', 'localcerts', 'thresholds', 'runthresholds', 'rights')
        $script:R.PaletteRights | Should -BeTrue
    }
    It 'works before any run, without the run column' {
        $script:R.EmptyRightsRows | Should -Be 21
        $script:R.EmptyRightsRun | Should -Be 0
        $script:R.EmptyPalette | Should -Be 'watchlist=True rights=True runthresholds=False'
    }
}
