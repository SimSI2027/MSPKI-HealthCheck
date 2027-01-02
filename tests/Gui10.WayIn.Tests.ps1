# GUI-10, the way in (docs\GUI-10.md, moments 2, 4 and 8): the Overview says "How sure" and "Not checked" on two lines of their own,
# every page that waits says so while a run is going on, and the hero says that a cancelled run is stopping. Measured in the real window,
# off-screen, with the example.test fixture (tests\fixtures\demo-results-v2.json) and the product's own functions.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:GuiFolder 'GuiModel.ps1'); . (Join-Path $script:GuiFolder 'GuiView.ps1'); . (Join-Path $script:GuiFolder 'GuiEntity.ps1'); . (Join-Path $script:GuiFolder 'GuiMission.ps1')
    . (Join-Path $script:GuiFolder 'GuiQuantum.ps1'); . (Join-Path $script:GuiFolder 'GuiMigration.ps1')
    $script:Fixture = Join-Path $script:FixturePath 'demo-results-v2.json'
    $script:Data = Read-MspkiGuiResults -Path $script:Fixture
    $script:Need = @($script:Data.Findings | Where-Object { $null -ne $_ -and [string]$_.Status -in @('Critical', 'Fail', 'Error', 'Warning') })
    function Get-TestConclusion { param($Finding) $d = Get-MspkiFindingDiagnosis -Finding $Finding; if ($null -eq $d -or $null -eq $d.PSObject.Properties['Conclusion']) { '' } else { [string]$d.Conclusion } }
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
    $script:Out = Join-Path $TestDrive 'out'
    $script:Run = Join-Path $script:Out 'run-now\results.json'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $script:Run)); [IO.File]::Copy($script:Fixture, $script:Run, $true)

    $script:W = (Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $script:Run, $script:Out) -Script {
            param($folder, $module, $run, $outRoot)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param([string]$Text, [string]$Title, [string]$Icon) }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.ShowInTaskbar = $false; $win.Show(); [void]$win.Activate()
            Wait-MspkiGuiIdle -Rounds 3
            $r = [ordered]@{}
            $live = { $d = Read-MspkiGuiResults -Path $run; [pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $run); ResultsPath = $run; ReportPath = ''; LogPath = '' } }
            # Whether a wrapping text shows all of its lines.
            $whole = { param($t) if ($null -eq $t -or -not $t.IsVisible) { return $false }; $one = New-Object System.Windows.Controls.TextBlock; $one.Text = $t.Text; $one.FontSize = $t.FontSize; $one.FontFamily = $t.FontFamily; $one.FontWeight = $t.FontWeight; $one.TextWrapping = 'Wrap'; $one.Measure((New-Object System.Windows.Size([math]::Max(1, $t.ActualWidth), 5000))); ($one.DesiredSize.Height -le $t.ActualHeight + 2) }
            $waits = {
                [ordered]@{
                    Findings = [string]$ui.TxtGridEmpty.Text; Objects = [string]$ui.TxtObjEmpty.Text; Services = [string]$ui.TxtSvcEmpty.Text; Pki = [string]$ui.TxtPkiEmpty.Text
                    Timeline = [string]$ui.TxtTlEmpty.Text; Map = [string]$ui.TxtMapPageEmpty.Text; Quantum = ([string]$ui.TxtQrEmptyTitle.Text + ' ' + [string]$ui.TxtQrEmptyText.Text)
                    Migration = ([string]$ui.TxtMgEmptyTitle.Text + ' ' + [string]$ui.TxtMgEmptyText.Text); Addresses = ([string]$ui.TxtPkiAddrEmptyTitle.Text + ' ' + [string]$ui.TxtPkiAddrEmptyText.Text)
                    PkiRun = [string]$ui.BtnPkiRun.Visibility; MigrationRun = [string]$ui.BtnMgEmptyRun.Visibility
                }
            }
            # ----- before the first run -----
            foreach ($t in $ui.TabMap, $ui.TabMigration, $ui.TabPki, $ui.TabSummary) { $ui.Tabs.SelectedItem = $t; Wait-MspkiGuiIdle -Rounds 2 }
            $r.Before = & $waits
            $r.RowsBefore = [string]$ui.LblGlanceSure.Visibility

            # ----- a run is going on (nothing is scanned: the window is only told that a run has started) -----
            $g.Run = [pscustomobject]@{ PowerShell = $null; Handle = $null; Runspace = $null; Control = @{}; CancelRequested = $null }
            Set-MspkiGuiBusy -Busy $true; Update-MspkiGuiWaitingPage
            foreach ($t in $ui.TabMap, $ui.TabMigration, $ui.TabPki, $ui.TabSummary) { $ui.Tabs.SelectedItem = $t; Wait-MspkiGuiIdle -Rounds 2 }
            $r.During = & $waits
            $r.RowsDuring = [string]$ui.LblGlanceSure.Visibility
            $r.HeroRunning = [string]$ui.BannerTitle.Text
            # ----- Cancel: the hero says that it is stopping -----
            Request-MspkiGuiCancel; Update-MspkiGuiRunningHero; Wait-MspkiGuiIdle -Rounds 2
            $r.StopTitle = [string]$ui.BannerTitle.Text; $r.StopText = [string]$ui.BannerText.Text; $r.StopBand = [string]$ui.ScoreBand.Content.Text
            $r.StopCancelEnabled = [bool]$ui.BtnRunningCancel.IsEnabled
            # a second tick keeps the words
            Update-MspkiGuiRunningHero; $r.StopTitleAgain = [string]$ui.BannerTitle.Text
            $g.Run = $null; Set-MspkiGuiBusy -Busy $false; Clear-MspkiGuiResult; Wait-MspkiGuiIdle -Rounds 2
            $r.After = & $waits
            # ----- a run has ended and its results are being put on the pages -----
            $g.WaitArriving = $true; Update-MspkiGuiWaitingPage; $r.Arriving = & $waits
            $g.WaitArriving = $false; Update-MspkiGuiWaitingPage; $r.AfterArriving = & $waits

            # ----- the result arrives -----
            $g.MapSync = $true
            Show-MspkiGuiRunResult -Result (& $live); [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 4
            $r.RowsShown = [string]$ui.LblGlanceSure.Visibility
            $r.SureLabel = [string]$ui.LblGlanceSure.Text; $r.Sure = [string]$ui.TxtGlanceSure.Text; $r.SureName = [System.Windows.Automation.AutomationProperties]::GetName($ui.TxtGlanceSure)
            $r.UnreadLabel = [string]$ui.LblGlanceUnread.Text; $r.UnreadLabelShown = [bool]$ui.LblGlanceUnread.IsVisible
            $r.Detail = [string]$ui.BannerDetail.Text; $r.DetailShown = [bool]$ui.BannerDetail.IsVisible
            $r.Unread = [string]$ui.TxtGlanceUnread.Text; $r.UnreadShown = [bool]$ui.TxtGlanceUnread.IsVisible
            $r.UnreadName = [System.Windows.Automation.AutomationProperties]::GetName($(if ($ui.BannerDetail.IsVisible) { $ui.BannerDetail } else { $ui.TxtGlanceUnread }))
            $r.Expected = (Get-MspkiGuiSureLine -Findings @($g.Data.Findings)).Text
            $r.Title = [string]$ui.BannerTitle.Text
            foreach ($size in @(@('Start', 1360, 860), @('Min', $win.MinWidth, $win.MinHeight), @('Wide', 1920, 1080))) {
                $win.Width = $size[1]; $win.Height = $size[2]; Wait-MspkiGuiIdle -Rounds 4
                $r[$size[0] + 'SureWhole'] = (& $whole $ui.TxtGlanceSure)
                $r[$size[0] + 'UnreadWhole'] = $(if ($ui.BannerDetail.IsVisible) { $true } else { & $whole $ui.TxtGlanceUnread })
                # The label and its text start on the same line, and the two rows are inside the card.
                $a = $ui.LblGlanceSure.TranslatePoint((New-Object System.Windows.Point(0, 0)), $ui.Banner); $b = $ui.TxtGlanceSure.TranslatePoint((New-Object System.Windows.Point(0, 0)), $ui.Banner)
                $r[$size[0] + 'SameLine'] = ([math]::Abs($a.Y - $b.Y) -le 3)
                $r[$size[0] + 'LabelLeft'] = ($a.X -lt $b.X)
                $r[$size[0] + 'Inside'] = ($b.X + $ui.TxtGlanceSure.ActualWidth -le $ui.Banner.ActualWidth)
                # The first action is still in the first screen of a live run.
                $ui.ActionList.UpdateLayout()
                $p = $ui.ActionList.TranslatePoint((New-Object System.Windows.Point(0, 0)), $win.Content)
                $r[$size[0] + 'ActionTop'] = [math]::Round($p.Y); $r[$size[0] + 'ViewBottom'] = [math]::Round($win.Content.ActualHeight - 28)
            }
            $win.Width = 1360; $win.Height = 860; Wait-MspkiGuiIdle -Rounds 2
            # The contrast theme keeps the rows readable (the labels use theme brushes).
            $r.LabelBrush = [string]($ui.LblGlanceSure.Foreground -is [System.Windows.Media.Brush])
            # ----- a file opened from disk says the same -----
            Open-MspkiGuiResultsFile -Path $run; [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 4
            $r.FileSure = [string]$ui.TxtGlanceSure.Text; $r.FileRows = [string]$ui.LblGlanceSure.Visibility
            # ----- what follows from the most urgent action has a line of its own -----
            $r.FollowsHidden = [string]$ui.BannerFollows.Visibility
            $keep = [string]$g.HeadlineText
            Set-MspkiGuiHeadlineText -Text '3 actions need attention. Most urgent: The CA does not start. 2 of the others follow from it. 1 check was not read: the CA database of 2 CAs.'; Wait-MspkiGuiIdle -Rounds 2
            $r.FollowsShown = [string]$ui.BannerFollows.Visibility; $r.FollowsText = [string]$ui.BannerFollows.Text; $r.FollowsTitle = [string]$ui.BannerTitle.Text; $r.FollowsDetail = [string]$ui.BannerDetail.Text
            Set-MspkiGuiHeadlineText -Text $keep
            $win.Close()
            [pscustomobject]$r
        })[-1]
}

Describe 'One voice for a page that waits (Get-MspkiGuiWaitText)' {
    It 'says what to do when there is no run, and that the run is going on when there is one' {
        Get-MspkiGuiWaitText -What 'the map' | Should -Be 'No results yet. Run the health check, or open an earlier run, to see the map.'
        Get-MspkiGuiWaitText -What 'the map' -Running $true | Should -Be 'The run is in progress. This page shows the map when it finishes; the Overview shows the run live.'
    }
    It 'the Quantum Readiness and the Plan a migration pages use the same two beginnings' {
        (Get-MspkiGuiQuantumView -Data $null).EmptyTitle | Should -Be 'No results yet'
        (Get-MspkiGuiQuantumView -Data $null -Running).EmptyTitle | Should -Be 'The run is in progress'
        (Get-MspkiGuiQuantumView -Data $null -Running).EmptyText | Should -Match 'when the run finishes'
        (Get-MspkiGuiMigrationEmptyState -Running $true).Title | Should -Be 'The run is in progress'
        (Get-MspkiGuiMigrationEmptyState -Running $true).Text | Should -Match 'when it finishes'
        (Get-MspkiGuiMigrationEmptyState -Running $true).Text | Should -Match 'plans and never acts'
    }
}

Describe 'How sure (Get-MspkiGuiSureLine)' {
    BeforeAll {
        $script:Known = @($script:Need | Where-Object { (Get-TestConclusion $_) -in @('Known', 'SeveralSeen') })
        $script:Open = @($script:Need | Where-Object { (Get-TestConclusion $_) -notin @('Known', 'SeveralSeen') })
    }
    It 'the fixture has findings of both kinds, so both sentences are tested on real findings' {
        $script:Known.Count | Should -BeGreaterThan 0
        $script:Open.Count | Should -BeGreaterThan 0
    }
    It 'counts the findings that need attention by what the engine concluded for each' {
        $s = Get-MspkiGuiSureLine -Findings @($script:Data.Findings)
        $s.Total | Should -Be $script:Need.Count
        $s.Found | Should -Be $script:Known.Count
        $s.Open | Should -Be $script:Open.Count
        $s.Text | Should -Match ('^This run found the cause of {0} of the {1} findings that need attention\.' -f $script:Known.Count, $script:Need.Count)
        $s.Text | Should -Match 'several causes fit'
        $s.Text | Should -Match 'one quick look decides'
    }
    It 'says so when every cause was found, when none was, and when nothing needs attention' {
        (Get-MspkiGuiSureLine -Findings $script:Known).Text | Should -Match '^This run found the cause of (the one finding|all \d+ findings) that needs? attention\.$'
        (Get-MspkiGuiSureLine -Findings $script:Open).Text | Should -Match '^Several causes fit for '
        (Get-MspkiGuiSureLine -Findings $script:Open).Text | Should -Match 'one quick look decides'
        $pass = @($script:Data.Findings | Where-Object { [string]$_.Status -eq 'Pass' })
        (Get-MspkiGuiSureLine -Findings $pass).Text | Should -Be 'No check of this run failed or warned, so there is no cause to find.'
        (Get-MspkiGuiSureLine -Findings @()).Total | Should -Be 0
    }
    It 'never claims a cause that the engine did not conclude' {
        $s = Get-MspkiGuiSureLine -Findings $script:Open
        $s.Found | Should -Be 0
        $s.Text | Should -Not -Match 'found the cause'
    }
}

Describe 'Not checked (Get-MspkiGuiNotCheckedLine)' {
    It 'names what was not read when something was, and says "nothing" only when every check ran' {
        $m = Get-MspkiGuiMissionData -Data $script:Data -Index $null
        $line = Get-MspkiGuiNotCheckedLine -Score $m.Score -Coverage $m.Coverage -Completed $true
        if ([string]$m.Coverage.State -eq 'Full') { $line | Should -Match '^Nothing: ' } else { $line | Should -Not -Match '^Nothing' ; $line | Should -Match 'check' }
        # The run's own coverage object with the two values a run has when every check ran (no run of the fixtures is a full one).
        $full = $m.Coverage | Select-Object -Property *; $full.State = 'Full'; $full.ChecksTotal = 20; $full.ChecksRan = 20; if ($null -ne $full.PSObject.Properties['AdminOnly']) { $full.AdminOnly = $null }
        $score = Get-MspkiGuiHealthScore -Findings @($script:Data.Findings | Where-Object { [string]$_.Status -eq 'Pass' }) -Completed $true -HasCa $true -Coverage $full
        Get-MspkiGuiNotCheckedLine -Score $score -Coverage $full -Completed $true | Should -Be 'Nothing: all 20 checks of this run ran.'
        Get-MspkiGuiNotCheckedLine -Score $score -Coverage $full -Completed $false | Should -Match '^The run did not finish'
        Get-MspkiGuiNotCheckedLine -Score $score -Coverage $null -Completed $true | Should -Match 'does not say'
    }
}

Describe 'The pages while the results of a finished run arrive' {
    It 'the sentence says that they are arriving, and a running run comes first' {
        Get-MspkiGuiWaitText -What 'the map' -Arriving $true | Should -Be 'The results are arriving. This page shows the map in a moment.'
        Get-MspkiGuiWaitText -What 'the map' -Running $true -Arriving $true | Should -Match '^The run is in progress'
    }
    It 'no page tells the user to run the check that has just finished' {
        foreach ($k in 'Findings', 'Objects', 'Services', 'Pki', 'Timeline', 'Map', 'Quantum', 'Migration', 'Addresses') {
            $script:W.Arriving.$k | Should -Match '^The results are arriving' -Because $k
            $script:W.Arriving.$k | Should -Not -Match 'Run the health check|Run a health check' -Because $k
            if ($k -eq 'Migration') { $script:W.AfterArriving.$k | Should -Match 'Run the health check, or open an earlier run' } else { $script:W.AfterArriving.$k | Should -Match '^No results yet' -Because $k }
        }
        $script:W.Arriving.PkiRun | Should -Be 'Collapsed'; $script:W.Arriving.MigrationRun | Should -Be 'Collapsed'
        $script:W.AfterArriving.PkiRun | Should -Be 'Visible'; $script:W.AfterArriving.MigrationRun | Should -Be 'Visible'
    }
}
Describe 'The headline gives "follows from it" a line of its own' {
    It 'so that the title stays short and everything in the detail is about what was not read' {
        $p = Split-MspkiGuiHeadline -Text '3 actions need attention. Most urgent: The CA does not start. 2 of the others follow from it. 1 check was not read: the CA database of 2 CAs.'
        $p.Title | Should -Be '3 actions need attention. Most urgent: The CA does not start.'
        $p.Follows | Should -Be '2 of the others follow from it.'
        $p.Detail | Should -Be '1 check was not read: the CA database of 2 CAs.'
        $q = Split-MspkiGuiHeadline -Text '2 actions need attention. Most urgent: The CA does not start. 1 of the others follows from it.'
        $q.Follows | Should -Be '1 of the others follows from it.'
        $q.Detail | Should -Be ''
        (Split-MspkiGuiHeadline -Text 'Everything checked is healthy.').Follows | Should -Be ''
    }
    It 'the window shows it under the headline, and hides the line when nothing follows' {
        $script:W.FollowsShown | Should -Be 'Visible'; $script:W.FollowsText | Should -Be '2 of the others follow from it.'
        $script:W.FollowsTitle | Should -Be '3 actions need attention. Most urgent: The CA does not start.'
        $script:W.FollowsDetail | Should -Be '1 check was not read: the CA database of 2 CAs.'
        $script:W.FollowsHidden | Should -Be 'Collapsed'
    }
}
Describe 'The window: pages that wait' {
    It 'before a run every page begins with "No results yet" and offers the run' {
        foreach ($k in 'Findings', 'Objects', 'Services', 'Pki', 'Timeline', 'Map', 'Quantum', 'Addresses') { $script:W.Before[$k] | Should -Match '^No results yet' -Because $k }
        $script:W.Before.Migration | Should -Match 'Run the health check, or open an earlier run'
        $script:W.Before.PkiRun | Should -Be 'Visible'
        $script:W.Before.MigrationRun | Should -Be 'Visible'
    }
    It 'while a run is going on every page says so, and none tells the user to run the health check' {
        foreach ($k in 'Findings', 'Objects', 'Services', 'Pki', 'Timeline', 'Map', 'Quantum', 'Migration', 'Addresses') {
            $script:W.During[$k] | Should -Match '^The run is in progress' -Because $k
            $script:W.During[$k] | Should -Not -Match 'Run the health check|Run a health check' -Because $k
        }
        $script:W.During.PkiRun | Should -Be 'Collapsed'
        $script:W.During.MigrationRun | Should -Be 'Collapsed'
    }
    It 'after the run the pages say "No results yet" again' {
        foreach ($k in 'Findings', 'Objects', 'Services', 'Pki', 'Timeline', 'Map', 'Quantum') { $script:W.After[$k] | Should -Match '^No results yet' -Because $k }
    }
}

Describe 'The window: a cancelled run' {
    It 'the hero says that it is stopping and that what was found is being saved, and keeps saying it' {
        $script:W.HeroRunning | Should -Be 'Checking your PKI'
        $script:W.StopTitle | Should -Be 'Stopping the run'
        $script:W.StopText | Should -Match 'What was found so far is being saved'
        $script:W.StopBand | Should -Be 'Stopping'
        $script:W.StopTitleAgain | Should -Be 'Stopping the run'
        $script:W.StopCancelEnabled | Should -BeFalse
    }
}

Describe 'The window: the result arrives' {
    It 'the two lines are hidden before and during a run and shown with a result' {
        $script:W.RowsBefore | Should -Be 'Collapsed'
        $script:W.RowsDuring | Should -Be 'Collapsed'
        $script:W.RowsShown | Should -Be 'Visible'
        $script:W.FileRows | Should -Be 'Visible'
    }
    It '"How sure" says what the engine concluded, with a name a screen reader reads' {
        $script:W.SureLabel | Should -Be 'How sure'
        $script:W.Sure | Should -Be $script:W.Expected
        $script:W.SureName | Should -Be ('How sure: ' + $script:W.Expected)
        $script:W.FileSure | Should -Be $script:W.Expected
    }
    It '"Not checked" is always answered: by the rest of the headline, or by a sentence of its own' {
        $script:W.UnreadLabel | Should -Be 'Not checked'
        $script:W.UnreadLabelShown | Should -BeTrue
        ($script:W.DetailShown -xor $script:W.UnreadShown) | Should -BeTrue
        if ($script:W.UnreadShown) { $script:W.Unread | Should -Not -BeNullOrEmpty }
        $script:W.UnreadName | Should -Match '^Not checked: '
    }
    It 'at <_> nothing of the two lines is cut, the label stands beside its text, and the first action stays in the first screen' -ForEach 'Start', 'Min', 'Wide' {
        $script:W.($_ + 'SureWhole') | Should -BeTrue
        $script:W.($_ + 'UnreadWhole') | Should -BeTrue
        $script:W.($_ + 'SameLine') | Should -BeTrue
        $script:W.($_ + 'LabelLeft') | Should -BeTrue
        $script:W.($_ + 'Inside') | Should -BeTrue
        $script:W.($_ + 'ActionTop') | Should -BeLessThan $script:W.($_ + 'ViewBottom')
    }
}
