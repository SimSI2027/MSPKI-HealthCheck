# FIX-5 of 2026-12-26, the window findings of CHECK-5 (C5-24 to C5-29), measured in the real window, off-screen: a choice made right after
# a run, the notices over the actions, the messages of the Findings list, the smallest window on "Plan a migration", the heading of a
# chain, and a results file that was edited. The runs are the example.test fixture (tests\fixtures\demo-results-v2.json).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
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
    $script:Fixture = Join-Path $script:FixturePath 'demo-results-v2.json'
    $script:Run = Join-Path $script:Out 'run-now\results.json'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $script:Run)); [IO.File]::Copy($script:Fixture, $script:Run, $true)
    # The same file with a text where a finding should be, and a finding whose status is a word this product does not know.
    $script:Edited = Join-Path $script:Out 'run-edited\results.json'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $script:Edited))
    $text = [IO.File]::ReadAllText($script:Fixture)
    $at = [regex]::Match($text, '"Findings"\s*:\s*\[')
    [IO.File]::WriteAllText($script:Edited, $text.Insert($at.Index + $at.Length, '"this is no finding",{"Id":"F9001","Status":"Wonderful","Category":"CA","StatusCode":"OK","Message":"An edited finding.","Confidence":"Confirmed"},'), (New-Object Text.UTF8Encoding $false))

    $script:W = (Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $script:Run, $script:Edited, $script:Out) -Script {
            param($folder, $module, $run, $edited, $outRoot)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            $script:Messages = New-Object System.Collections.ArrayList
            function Show-MspkiGuiMessage { param([string]$Text, [string]$Title, [string]$Icon) [void]$script:Messages.Add($Text) }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.ShowInTaskbar = $false; $win.Show(); [void]$win.Activate()
            Wait-MspkiGuiIdle -Rounds 3
            $r = [ordered]@{}
            $live = { $d = Read-MspkiGuiResults -Path $run; [pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $run); ResultsPath = $run; ReportPath = ''; LogPath = '' } }
            $all = {
                param($top, [scriptblock]$test)
                $o = New-Object System.Collections.ArrayList; $st = New-Object System.Collections.Stack; $st.Push($top)
                while ($st.Count -gt 0) {
                    $el = $st.Pop()
                    if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                    if (& $test $el) { [void]$o.Add($el) }
                    if ($el -is [System.Windows.Media.Visual]) { $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el); for ($i = $c - 1; $i -ge 0; $i--) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) } }
                }
                $o.ToArray()
            }
            $rect = { param($el) $p = $el.TranslatePoint((New-Object System.Windows.Point(0, 0)), $win.Content); New-Object System.Windows.Rect($p.X, $p.Y, $el.ActualWidth, $el.ActualHeight) }
            # Lets the window work until a condition holds (20 s at most).
            $until = { param([scriptblock]$cond) for ($round = 0; $round -lt 1000 -and -not (& $cond); $round++) { [void]$win.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action] { }); [Threading.Thread]::Sleep(2) } }

            # ----- C5-24: the first action, chosen as soon as it is on screen after a run -----
            # The end of the first step is caught before the pages are built: "early" says whether the list was still missing.
            $choose = {
                param([scriptblock]$act)
                $g.Actions = $null
                Show-MspkiGuiRunResult -Result (& $live) -Defer
                & $until { $null -ne $g.Actions -and @($g.Actions).Count -gt 0 }
                $early = ($g.RowById.Count -eq 0)
                & $act
                $said = [string]$ui.TxtShowing.Text; $tab = [string]$ui.Tabs.SelectedItem.Name
                & $until { [int]$g.ShowDone -eq [int]$g.ShowGeneration }
                Wait-MspkiGuiIdle -Rounds 3
                [pscustomobject]@{ Early = $early; Said = $said; TabAtOnce = $tab; Tab = [string]$ui.Tabs.SelectedItem.Name }
            }
            $a = & $choose { $script:Tag = [string]@($g.Actions)[0].Tag; if (-not $script:Tag) { $script:Tag = [string]@($g.Actions)[0].Id }; $b = @(& $all $ui.ActionList { param($v) $v -is [System.Windows.Controls.Button] -and [string]$v.Tag })[0]; if ($null -eq $b) { $ui.ActionList.UpdateLayout(); $b = @(& $all $ui.ActionList { param($v) $v -is [System.Windows.Controls.Button] -and [string]$v.Tag })[0] }; $script:Tag = [string]$b.Tag; $b.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, $b))) }
            $r.Early = $a.Early; $r.Said = $a.Said; $r.TabAtOnce = $a.TabAtOnce; $r.ActionTab = $a.Tab
            $r.ActionWant = $script:Tag; $r.ActionGot = [string]$ui.FindingsGrid.SelectedItem.Id
            # The end of the run was said in the heading (or in a notice): where it stands against what can be chosen on the Overview.
            $ui.Tabs.SelectedItem = $ui.TabSummary; $g.Settings.TourDone = $false; Request-MspkiGuiTourOffer; Complete-MspkiGuiRunShown; $ui.ActionList.BringIntoView(); Wait-MspkiGuiIdle -Rounds 3
            $notes = @($ui.ToastHost.Children) + $(if ($ui.ContainsKey('HeadNotes')) { @($ui.HeadNotes.Children) } else { @() })
            $r.NoteCount = $notes.Count
            $r.NoteWords = (@($notes | ForEach-Object { [System.Windows.Automation.AutomationProperties]::GetName($_) }) -join ' | ')
            $targets = @(& $all $ui.PanelResults { param($v) $v -is [System.Windows.Controls.Primitives.ButtonBase] })
            if ($ui.ContainsKey('HeadNotes')) { $mine = @(& $all $ui.HeadNotes { param($v) $v -is [System.Windows.Controls.Primitives.ButtonBase] }); $targets = @($targets | Where-Object { $mine -notcontains $_ }) }
            $r.Targets = $targets.Count
            $hit = 0; foreach ($nn in $notes) { $a1 = & $rect $nn; foreach ($t in $targets) { $c = [System.Windows.Rect]::Intersect($a1, (& $rect $t)); if (-not $c.IsEmpty -and $c.Width -gt 1 -and $c.Height -gt 1) { $hit++ } } }
            $r.Covered = $hit
            $r.Stops = @(Get-MspkiGuiTourStop).Count
            # A choice of an area and of an object type, made as early.
            $a = & $choose { Show-MspkiGuiAllActions }; $r.AllTab = $a.Tab; $r.AllFiltered = ([int]$ui.FindingsGrid.Items.Count -lt [int]$g.Rows.Count)
            $a = & $choose { Show-MspkiGuiObjectsOfType -Type 'CA' }; $r.TypeTab = $a.Tab; $r.TypeCount = [int]$ui.ObjList.Items.Count; $r.TypeOther = @($ui.ObjList.Items | Where-Object { [string]$_.Type -ne 'CA' }).Count
            # Going somewhere else before the page is ready: the late choice does not pull the user back.
            $a = & $choose { Show-MspkiGuiFinding -Id $script:Tag; $ui.Tabs.SelectedItem = $ui.TabLog }; $r.LeftTab = $a.Tab

            # ----- C5-26: the messages of the Findings list -----
            $ui.Tabs.SelectedItem = $ui.TabFindings; Wait-MspkiGuiIdle -Rounds 3
            foreach ($size in @(@('Start', 1360, 860), @('Wide', 1920, 1080), @('Min', $win.MinWidth, $win.MinHeight))) {
                $win.Width = $size[1]; $win.Height = $size[2]; Wait-MspkiGuiIdle -Rounds 4
                $msg = @(& $all $ui.FindingsGrid { param($v) $v -is [System.Windows.Controls.TextBlock] -and $v.DataContext -and [string]$v.Text -and [string]$v.Text -ceq [string]$v.DataContext.Message })
                $lines = 1; $cut = 0; $room = 0
                foreach ($m in $msg) {
                    $one = New-Object System.Windows.Controls.TextBlock; $one.Text = $m.Text; $one.FontSize = $m.FontSize; $one.FontFamily = $m.FontFamily; $one.TextWrapping = 'Wrap'; $one.LineHeight = $m.LineHeight; $one.LineStackingStrategy = $m.LineStackingStrategy; $one.Measure((New-Object System.Windows.Size([math]::Max(1, $m.ActualWidth), 5000)))
                    $lines = [math]::Max($lines, [math]::Round($m.ActualHeight / 15.5)); if ($one.DesiredSize.Height -gt $m.ActualHeight + 2) { $cut++; if ($m.ActualHeight -lt 20) { $room++ } }
                }
                $r[$size[0] + 'Rows'] = $msg.Count; $r[$size[0] + 'Lines'] = $lines; $r[$size[0] + 'Cut'] = $cut; $r[$size[0] + 'CutOneLine'] = $room
                $short = @($msg | Where-Object { $_.ActualHeight -lt 20 })[0]
                if ($null -ne $short) { $p = $short; while ($null -ne $p -and $p -isnot [System.Windows.Controls.DataGridRow]) { $p = [System.Windows.Media.VisualTreeHelper]::GetParent($p) }; $r[$size[0] + 'ShortRow'] = [double]$p.ActualHeight }
            }

            # ----- C5-25: "Plan a migration" in the smallest window, from a file (its bars cost room) and from a run -----
            foreach ($how in 'File', 'Live') {
                $win.Width = 1360; $win.Height = 860
                $g.MapSync = $true
                if ($how -eq 'File') { Open-MspkiGuiResultsFile -Path $run } else { Show-MspkiGuiRunResult -Result (& $live) }
                $m = Get-MspkiGuiMigrationState
                $ui.Tabs.SelectedItem = $ui.TabMigration; [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 3
                $rb = @(& $all $ui.MgServers { param($v) $v -is [System.Windows.Controls.RadioButton] })[0]; $rb.IsChecked = $true; Wait-MspkiGuiIdle -Rounds 2
                $ui.BtnMgPlan.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 3
                $win.Width = $win.MinWidth; $win.Height = $win.MinHeight; Wait-MspkiGuiIdle -Rounds 4
                $ui.RbMgDepends.IsChecked = $true; Wait-MspkiGuiIdle -Rounds 4
                $gr = & $rect $ui.MgDependGrid; $whole = 0
                foreach ($row in @(& $all $ui.MgDependGrid { param($v) $v -is [System.Windows.Controls.DataGridRow] })) { $b = & $rect $row; if ($b.Top -ge $gr.Top -and $b.Bottom -le $gr.Bottom + 1) { $whole++ } }
                $r[$how + 'DependRows'] = $whole; $r[$how + 'DependSay'] = ('grid {0:N0} rows {1}' -f $gr.Height, (@(& $all $ui.MgDependGrid { param($v) $v -is [System.Windows.Controls.DataGridRow] } | ForEach-Object { $_.ActualHeight.ToString('0') }) -join ','))
                $ui.RbMgRunbook.IsChecked = $true; Wait-MspkiGuiIdle -Rounds 4
                $sc = & $rect $ui.MgStepScroll; $ti = & $rect $ui.TxtMgStepWhat
                $r[$how + 'TitleWhole'] = ($ti.Top -ge $sc.Top -and $ti.Bottom -le $sc.Bottom + 1)
                $r[$how + 'UnderTitle'] = [math]::Round($sc.Bottom - $ti.Bottom)
                # A word broken inside: a phase title that needs more lines than it has words.
                $broken = @(); foreach ($t in @(& $all $ui.MgPhases { param($v) $v -is [System.Windows.Controls.TextBlock] -and $v.DataContext -and [string]$v.Text -ceq [string]$v.DataContext.Title })) {
                    foreach ($w in ([string]$t.Text -split ' ')) { $one = New-Object System.Windows.Controls.TextBlock; $one.Text = $w; $one.FontSize = $t.FontSize; $one.FontFamily = $t.FontFamily; $one.FontWeight = $t.FontWeight; $one.Measure((New-Object System.Windows.Size(5000, 5000))); if ($one.DesiredSize.Width -gt $t.ActualWidth + 0.5) { $broken += $w } } }
                $r[$how + 'Broken'] = ($broken -join ',')
                # Every height around the point where the low layout starts settles (one that took turns with itself would never end).
                if ($how -eq 'Live') {
                    $flips = 0; $seenLow = @{}
                    foreach ($h in 600..760) { if ($h % 4) { continue }; $win.Height = $h; [void]$win.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action] { }); $a1 = [bool]$ui.MgBody.Tag; $m1 = [double]$ui.MgBody.ActualHeight; $win.UpdateLayout(); [void]$win.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action] { }); if ($a1 -ne [bool]$ui.MgBody.Tag -or $m1 -ne [double]$ui.MgBody.ActualHeight) { $flips++ }; $seenLow[[string]$a1] = 1 }
                    $r.Flips = $flips; $r.BothLayouts = $seenLow.Count
                }
                if ($how -eq 'File') { $r.FileSays = [string]$ui.TxtMgReadOnly.Text; $r.FileBar = [string]$ui.MgReadOnly.Visibility }
            }

            # ----- C5-29: an edited file -----
            $win.Width = 1360; $win.Height = 860; $script:Messages.Clear()
            Open-MspkiGuiResultsFile -Path $edited; Wait-MspkiGuiIdle -Rounds 3
            $r.EditedMessages = (@($script:Messages) -join ' | '); $r.EditedNote = [string]$ui.TxtNote.Text; $r.EditedRows = [int]$g.Rows.Count
            $r.EditedReport = [IO.File]::ReadAllText((New-MspkiGuiReadOnlyReport -Data $g.Data -OutputRoot $outRoot)) -match 'could not be read'
            $script:Messages.Clear(); Open-MspkiGuiResultsFile -Path $run; Wait-MspkiGuiIdle -Rounds 2; $r.CleanNote = [string]$ui.TxtNote.Text; $r.CleanRows = [int]$g.Rows.Count
            $win.Close()
            [pscustomobject]$r
        }) | Where-Object { $_ -isnot [string] } | Select-Object -Last 1
}

Describe 'C5-24: the first thing chosen after a run opens' {
    It 'was chosen before the list of findings was there' { $script:W.Early | Should -BeTrue }
    It 'opens the Findings page at once and says that it is being built' { $script:W.TabAtOnce | Should -Be 'TabFindings'; $script:W.Said | Should -Match 'being built' }
    It 'shows the finding of that action when the list is ready' { $script:W.ActionTab | Should -Be 'TabFindings'; $script:W.ActionWant | Should -Not -BeNullOrEmpty; $script:W.ActionGot | Should -BeExactly $script:W.ActionWant }
    It 'does the same for "All actions" and for a tile of the Overview' { $script:W.AllTab | Should -Be 'TabFindings'; $script:W.AllFiltered | Should -BeTrue; $script:W.TypeTab | Should -Be 'TabObjects'; $script:W.TypeCount | Should -BeGreaterThan 0; $script:W.TypeOther | Should -Be 0 }
    It 'does not pull the user back who has gone to another page' { $script:W.LeftTab | Should -Be 'TabLog' }
}

Describe 'C5-27: the notes after a run cover nothing' {
    It 'says that the run finished and offers the tour' { $script:W.NoteCount | Should -Be 2; $script:W.NoteWords | Should -Match 'Run finished'; $script:W.NoteWords | Should -Match 'New here\?' }
    It 'lies over nothing that can be chosen, at the size the window starts with' { $script:W.Targets | Should -BeGreaterThan 5; $script:W.Covered | Should -Be 0 }
    It 'names as many stops as the tour has, here and in the command palette' {
        $script:W.Stops | Should -Be 5; $script:W.NoteWords | Should -Match 'Five'
        [IO.File]::ReadAllText((Join-Path $script:GuiFolder 'GuiPalette.ps1')) | Should -Match "'Five stops on the Overview"
    }
}

Describe 'C5-26: the Findings list shows the words that decide' {
    It 'cuts no message after one line (<_>)' -ForEach @('Start', 'Wide', 'Min') { $script:W."${_}Rows" | Should -BeGreaterThan 3; $script:W."${_}CutOneLine" | Should -Be 0; $script:W."${_}Lines" | Should -BeLessOrEqual 2 }
    It 'at 1920 wide shows most messages whole (a very long one ends in an ellipsis after two lines, whole in the pane beside it)' { $script:W.WideCut | Should -BeLessThan ($script:W.WideRows / 2) }
    It 'keeps a row with a short message as low as before' { $script:W.WideShortRow | Should -BeLessOrEqual 37 }
}

Describe 'C5-25: "Plan a migration" in the smallest window' {
    It '"What depends on it" shows whole rows (<_>)' -ForEach @('File', 'Live') { Write-Host ('    ' + $script:W."${_}DependSay"); $script:W."${_}DependRows" | Should -BeGreaterOrEqual 2 }
    It 'the runbook shows the title of the step and the text under it (<_>)' -ForEach @('File', 'Live') { $script:W."${_}TitleWhole" | Should -BeTrue; $script:W."${_}UnderTitle" | Should -BeGreaterOrEqual 40 }
    It 'settles at every height between the two layouts' { $script:W.BothLayouts | Should -Be 2; $script:W.Flips | Should -Be 0 }
    It 'breaks no word of a phase (<_>)' -ForEach @('File', 'Live') { $script:W."${_}Broken" | Should -BeNullOrEmpty }
    It 'still says why nothing can be copied from a file' { $script:W.FileBar | Should -Be 'Visible'; $script:W.FileSays | Should -Match 'nothing can be copied or exported' }
}

Describe 'C5-28: the heading of a chain says which addresses it was judged by' {
    BeforeAll {
        . (Join-Path $script:GuiFolder 'GuiModel.ps1'); . (Join-Path $script:GuiFolder 'GuiView.ps1'); . (Join-Path $script:GuiFolder 'GuiEntity.ps1'); . (Join-Path $script:GuiFolder 'GuiApp.ps1')
        $script:Chain = {
            param([switch]$NoSettings)
            $e = @{}; $out = @{}; $in = @{}
            $add = { param($id, $type, $props) $e[$id] = [pscustomobject]@{ Id = $id; Type = $type; Name = $id; Properties = [pscustomobject]$props } }
            $rel = { param($from, $to, $type, $src) $x = [pscustomobject]@{ From = $from; To = $to; Type = $type; Confidence = 'Confirmed'; Sources = @($src) }; if (-not $out.ContainsKey($from)) { $out[$from] = @() }; $out[$from] += $x; if (-not $in.ContainsKey($to)) { $in[$to] = @() }; $in[$to] += $x }
            $end = '2030-01-01T00:00:00Z'
            & $add 'leaf' 'LocalCertificate' @{ Subject = 'CN=pc1.example.test'; Issuer = 'CN=Example-CA'; NotAfter = $end }
            & $add 'cacert' 'CACertificate' @{ Subject = 'CN=Example-CA'; Issuer = 'CN=Example-CA'; NotAfter = $end; SubjectKeyId = 'AA'; Role = 'Root' }
            & $add 'ca' 'CA' @{ }
            & $add 'crl' 'CRL' @{ NextUpdate = $end; ThisUpdate = '2026-12-01T00:00:00Z' }
            & $rel 'leaf' 'cacert' 'issuedBy' 'KeyIdentifier'; & $rel 'cacert' 'ca' 'certificateOf' 'AD'; & $rel 'crl' 'cacert' 'signedBy' 'Signature'
            if (-not $NoSettings) {
                & $add 'aia' 'Endpoint' @{ Url = 'http://pki.example.test/ca.crt'; Kinds = @('AIA'); Result = 'OK' }; & $rel 'ca' 'aia' 'references' 'CA:CertAiaUrls'; & $rel 'aia' 'cacert' 'servedBy' 'HTTP'; & $rel 'cacert' 'aia' 'publishedAt' 'HTTP'
            }
            $idx = @{ Entities = $e; Out = $out; In = $in; Findings = @{}; Obs = @{} }
            Get-MspkiGuiChainModel -Index $idx -StartId 'leaf' -FindingStatus @{} -Now ([datetime]'2026-12-26')
        }
    }
    It 'claims no addresses in a certificate that this run did not read' {
        foreach ($c in (& $script:Chain), (& $script:Chain -NoSettings)) {
            $c.Headline | Should -Not -Match 'from the addresses in the certificates'
            $c.Headline | Should -Match 'did not read'
            $c.HeadlineTone | Should -Not -Be 'Good'
        }
    }
    It 'speaks on the link of the addresses the CA writes' { (@((& $script:Chain).Links)[0]).Text | Should -Not -Match 'address(es)? in the certificate' }
}

Describe 'C5-29: a results file that was edited' {
    It 'opens without a message that it could not be shown' { $script:W.EditedMessages | Should -BeNullOrEmpty; $script:W.EditedRows | Should -Be ($script:W.CleanRows + 1) }
    It 'names over the results what could not be read' { $script:W.EditedNote | Should -Match 'could not be read'; $script:W.EditedNote | Should -Match 'not a finding|is not findings|not findings'; $script:W.EditedNote | Should -Match 'F9001' }
    It 'says nothing of the kind over a file that is whole' { $script:W.CleanNote | Should -Not -Match 'could not be read' }
    It 'still names it in the report made from the file' { $script:W.EditedReport | Should -BeTrue }
}