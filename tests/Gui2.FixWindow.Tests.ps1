# GUI-2 Part B in the real window (docs/GUI-DESIGN.md section 12): the fix card in a finding's details, the fix-script screen opened and
# used by keyboard alone, what lands on the clipboard and in the saved file, the confirmation in the window, the mark and the filter on
# the Findings page, the Overview and the palette, plain-language names on every new control, and the 50 ms rule for opening the screen.
# The window never runs a script: it copies text and writes one file under the output folder (tests/Fix3.FixScripts.Tests.ps1).
# FINISH-1 (docs/FIX-MODE.md section 12.7): a script is offered only for a cause the run confirmed, the card and the screen say that
# cause first, a removal script stays locked until the name of the retired CA is typed, and with several scripts the user chooses.
# Runs are written to TestDrive only, from the example.test fixture (example names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $folder = Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 100
    # Three findings with confirmed causes (stamped by the product's own writer, as an analyzer does): one repair script, one removal
    # script (with the proof that the earlier installation is retired), and one finding with two confirmed causes (two scripts).
    $extra = & (Get-Module MspkiHealthCheck) {
        $common = @{ Sources = @('Test'); Confidence = 'Confirmed'; Stage = 'Analysis'; Evidence = @('Test data (example names).') }
        $one = New-MspkiFinding @common -Category 'CA' -Target 'Example-Sub-CA2' -RelatedCA 'Example-Sub-CA2' -Status 'Fail' -StatusCode 'SERVICE_STOPPED' -Message 'Certificate Services on sub-ca02.corp.example.test is stopped.'
        Add-MspkiConfirmedCause -Finding $one -Cause 'ca-service-stopped' -Evidence 'The state of Certificate Services was read on the CA host sub-ca02.corp.example.test in this run: Stopped.'
        $rm = New-MspkiFinding @common -Category 'Hierarchy' -Target '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567' -RelatedCA 'Example Issuing CA 01' -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Message 'A certificate with the name of Example Issuing CA 01 (valid to 2027-01-01) that the CA itself does not list is in NTAuth but not in the AIA container: a leftover of an earlier installation that is still trusted for logon.'
        $proof = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example Issuing CA 01' -CaAnswered $true -CaListsCertificate $false -InAia $false -Thumbprint '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567'
        Add-MspkiConfirmedCause -Finding $rm -Cause 'ca-installation-retired' -Evidence $proof.Evidence -Proof $proof
        $two = New-MspkiFinding @common -Category 'CA' -Target 'Example-Sub-CA2' -RelatedCA 'Example-Sub-CA2' -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Message 'Example-Sub-CA2 has two confirmed faults (test data).'
        Add-MspkiConfirmedCause -Finding $two -Cause 'ca-service-stopped' -Evidence 'The state of Certificate Services was read on the CA host in this run: Stopped.'
        Add-MspkiConfirmedCause -Finding $two -Cause 'ca-not-in-cert-publishers' -Evidence 'The direct members of the Cert Publishers group and the computer account of the CA were read in this run: the account is not among them.'
        $n = 0
        foreach ($f in @($one, $rm, $two)) { $n++; $f.Id = 'F95{0:00}' -f $n; $f | Add-Member -NotePropertyName EntityIds -NotePropertyValue @() -Force }
        [void](Set-MspkiFindingKey -Findings @($one, $rm, $two))
        @($one, $rm, $two)
    }
    $doc.Findings = @($doc.Findings) + @($extra)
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
            # FIX-7 (owner decisions D28, D29): scripts are offered only for the check this window ran live, and RP-04 is Under revision.
            # The run is handed to the window as a finished live run hands it over (Show-MspkiGuiRunResult, the findings in memory), the
            # fix job runs on this thread, and RP-04 is treated as Offerable in THIS process's memory only (the catalog file is not
            # changed), so the removal sheet can still be tested. tests/Fix7.LiveOnly.Tests.ps1 proves that a file offers nothing.
            & (Get-Module MspkiHealthCheck) { foreach ($e in @(Get-MspkiFixScriptCatalog)) { if ([string]$e.Id -eq 'RP-04') { $e['State'] = 'Offerable' } } }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
            $g = $script:MspkiGui; $ui = $g.Ui
            $g.MapSync = $true
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
            $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
            $d = Read-MspkiGuiResults -Path $run
            Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $run); ResultsPath = $run; ReportPath = '' })
            & $settle
            $r = [ordered]@{}
            $peerOf = { param($el) [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($el) }
            $src = [System.Windows.PresentationSource]::FromVisual($win)
            # A real key, down and up, on the element that has the keyboard (as the window's own key handling sees it).
            $press = {
                param([System.Windows.Input.Key]$k)
                $t = [System.Windows.Input.Keyboard]::FocusedElement
                if ($null -eq $t) { $t = $win }
                foreach ($ev in @([System.Windows.Input.Keyboard]::PreviewKeyDownEvent, [System.Windows.Input.Keyboard]::KeyDownEvent, [System.Windows.Input.Keyboard]::PreviewKeyUpEvent, [System.Windows.Input.Keyboard]::KeyUpEvent)) {
                    $e = New-Object System.Windows.Input.KeyEventArgs([System.Windows.Input.Keyboard]::PrimaryDevice, $src, 0, $k)
                    $e.RoutedEvent = $ev; $t.RaiseEvent($e)
                }
                Wait-MspkiGuiIdle -Rounds 3
            }
            $find = { param($root, [scriptblock]$test) Find-MspkiGuiSnapshotVisual -Root $root -Test $test }
            # The clipboard, read and set with a few tries (another program may hold it for a moment).
            $clipGet = { $t = ''; foreach ($i in 1..8) { try { $t = [string][System.Windows.Clipboard]::GetText(); break } catch { Start-Sleep -Milliseconds 60 } }; $t }
            $clipSet = { param([string]$text) foreach ($i in 1..8) { try { [System.Windows.Clipboard]::SetText($text); break } catch { Start-Sleep -Milliseconds 60 } } }
            $fixButtons = { param($root) @(& { $list = New-Object System.Collections.ArrayList; $s2 = New-Object System.Collections.Stack; $s2.Push($root); while ($s2.Count -gt 0) { $e = $s2.Pop(); if ($e -is [System.Windows.UIElement] -and -not $e.IsVisible) { continue }; if ($e -is [System.Windows.Controls.Button] -and ([string]$e.Tag).StartsWith('fix:')) { [void]$list.Add($e) }; if ($e -is [System.Windows.Media.Visual]) { for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $i++) { $s2.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } } }; $list.ToArray() }) }

            # --- the run: which findings have a proven script -----------------------------------------------------------------------------
            $r.FixMap = (@($g.FixMap.Keys | Sort-Object) -join ',')
            . (Join-Path $folder '..\..\tests\TestTiming.ps1')
            # FIX-14: the run is shown again for each sample, so each is a fresh apply; the median of five after a warm-up.
            $r.FixApplyMs = Measure-TestMedianOfFive {
                $g.FixApplyMs = -1.0
                [void](Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $run); ResultsPath = $run; ReportPath = '' }))
                [void](& $settle)
                if ([double]$g.FixApplyMs -lt 0) { throw 'the answer of the fix job was not applied again' }
                [double]$g.FixApplyMs
            }
            $r.FixJobMs = [int]$g.FixJobMs
            $r.StatesCount = [int]$g.FixStates.Count
            $r.ChipVisible = [bool]($ui.ChipFix.Visibility -eq 'Visible'); $r.ChipCount = [string]$ui.RunChipFix.Text
            # --- Overview: the pill on an action and the line under the list ---------------------------------------------------------------
            [void](Invoke-MspkiGuiShortcut -Key 'D1' -Ctrl $true -Alt $false -Shift $false); & $settle
            $r.ActionsWithFix = @($g.Actions.Items | Where-Object { $_.HasFix }).Count
            $r.FixLineVisible = [bool]$ui.BtnFixFindings.IsVisible; $r.FixLine = [string]$ui.TxtFixFindings.Text
            $r.FixLineName = [string](& $peerOf $ui.BtnFixFindings).GetName()
            # --- Findings: the chip filters (through UI Automation's Toggle pattern, as a screen reader would) ----------------------------
            [void](Invoke-MspkiGuiShortcut -Key 'D2' -Ctrl $true -Alt $false -Shift $false); & $settle
            $r.RowsAll = @($ui.FindingsGrid.Items).Count
            # What UI Automation calls each row of the grid (found with the tester harness in GUI-2 D3: the rows were named by the text
            # of their object, "@{Id=...}").
            $ui.FindingsGrid.UpdateLayout()
            $rowPeers = @((& $peerOf $ui.FindingsGrid).GetChildren() | Where-Object { $_.GetAutomationControlType() -eq [System.Windows.Automation.Peers.AutomationControlType]::DataItem })
            $r.RowPeerNames = @($rowPeers | Select-Object -First 8 | ForEach-Object { [string]$_.GetName() })
            $r.RowPeerWant = @(@($ui.FindingsGrid.Items) | Select-Object -First 1 | ForEach-Object { '{0}: {1}. {2}' -f [string]$_.StatusWord, [string]$_.Target, [string]$_.MessageSay })[0]
            (& $peerOf $ui.ChipFix).GetPattern([System.Windows.Automation.Peers.PatternInterface]::Toggle).Toggle(); & $settle
            $r.RowsFix = @($ui.FindingsGrid.Items).Count
            $r.RowsFixIds = (@($ui.FindingsGrid.Items | ForEach-Object { [string]$_.Id } | Sort-Object) -join ',')
            $r.ShowingFix = [string]$ui.TxtShowing.Text
            $r.RowSay = [string]@($ui.FindingsGrid.Items)[0].MessageSay
            $r.ChipName = [string](& $peerOf $ui.ChipFix).GetName()
            Clear-MspkiGuiFilter; & $settle
            $r.RowsAfterClear = @($ui.FindingsGrid.Items).Count
            # --- the card of a finding with one fix script (a repair); the button is reached and pressed by keyboard --------------------
            $fid = [string](@($g.FixMap.Keys | Sort-Object | Where-Object { [int]$g.FixMap[$_] -eq 1 -and -not [bool]@($g.FixStates[$_].Views)[0].IsRemoval }) | Select-Object -First 1)
            $r.Fid = $fid
            Show-MspkiGuiFinding -Id $fid; & $settle
            $card = $ui.FindingHost.Content.Fix
            $r.CardState = [string]$card.State; $r.CardHeading = [string]$card.Heading; $r.CardRows = @($card.Rows).Count
            $r.CardRepairs = [string]@($card.Rows)[0].Repairs; $r.CardConfirmed = [string]@($card.Rows)[0].Confirmed
            # The cause and the evidence are on screen, above the title of the script.
            $shown = @(& { $s2 = New-Object System.Collections.Stack; $s2.Push($ui.FindingHost); while ($s2.Count -gt 0) { $e = $s2.Pop(); if ($e -is [System.Windows.UIElement] -and -not $e.IsVisible) { continue }; if ($e -is [System.Windows.Controls.TextBlock] -and [string]$e.Text) { [pscustomobject]@{ Text = [string]$e.Text; Y = $e.TranslatePoint((New-Object System.Windows.Point(0, 0)), $ui.FindingHost).Y } }; if ($e -is [System.Windows.Media.Visual]) { for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $i++) { $s2.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } } } })
            $yRepairs = @($shown | Where-Object { $_.Text -eq $r.CardRepairs })[0]; $yConfirmed = @($shown | Where-Object { $_.Text -eq $r.CardConfirmed })[0]; $yTitle = @($shown | Where-Object { $_.Text -eq [string]@($card.Rows)[0].Title })[0]
            $r.CardCauseFirst = [bool]($null -ne $yRepairs -and $null -ne $yConfirmed -and $null -ne $yTitle -and $yRepairs.Y -lt $yConfirmed.Y -and $yConfirmed.Y -lt $yTitle.Y)
            $open = & $find $ui.FindingHost { param($v) $v -is [System.Windows.Controls.Button] -and ([string]$v.Tag).StartsWith('fix:') }
            $r.OpenButtonName = $(if ($null -ne $open) { [string](& $peerOf $open).GetName() } else { '' })
            $r.OpenButtonFocusable = $(if ($null -ne $open) { [bool]$open.Focusable } else { $false })
            [void]$open.Focus(); Wait-MspkiGuiIdle -Rounds 2
            $r.OpenButtonFocused = [bool]$open.IsKeyboardFocused
            & $press ([System.Windows.Input.Key]::Return)
            & $settle
            $r.SheetOpen = [bool]($ui.FixLayer.Visibility -eq 'Visible')
            $r.SheetTitle = [string]$ui.TxtFixTitle.Text
            $r.SheetFocusOnCopy = [bool]$ui.BtnFixCopy.IsKeyboardFocused
            $r.OpenMsFirst = [double]$g.FixOpenMs
            $vm = $g.FixSheet
            $r.VmLeft = [int]$vm.LeftToFill; $r.VmLines = [int]$vm.ScriptLines; $r.VmId = [string]$vm.Id
            # --- every control of the sheet has a plain-language name; nothing reads as an engine type ------------------------------------
            $names = New-Object System.Collections.ArrayList; $bad = New-Object System.Collections.ArrayList
            $walk = New-Object System.Collections.Stack; $walk.Push($ui.FixLayer)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                if ($el -is [System.Windows.UIElement]) {
                    $p = & $peerOf $el
                    if ($null -ne $p) {
                        $nm = [string]$p.GetName()
                        if ($nm -match 'System\.|@\{|DataRowView') { [void]$bad.Add('TYPE NAME: ' + $nm) }
                        elseif (-not $nm.Trim() -and $el.Focusable -and $el.IsEnabled -and $p.IsKeyboardFocusable()) { [void]$bad.Add(('NO NAME: {0} {1}' -f $p.GetClassName(), $(if ($el -is [System.Windows.FrameworkElement]) { $el.Name } else { '' }))) }
                        elseif ($el.Focusable -and $p.IsKeyboardFocusable() -and $nm.Trim()) { [void]$names.Add(('{0}: {1}' -f $p.GetAutomationControlType(), $(if ($nm.Length -gt 70) { $nm.Substring(0, 70) } else { $nm }))) }
                    }
                }
                if ($el -is [System.Windows.Media.Visual]) { for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el); $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) } }
            }
            $r.SheetNames = @($names); $r.SheetBad = @($bad)
            # Order on the sheet: the cause first; risk, undo and the security note before the script; verify after it.
            $ui.FixCard.UpdateLayout()
            $yOf = { param([string]$name) $b = & $find $ui.FixScroll { param($v) $v -is [System.Windows.Controls.TextBox] -and [string][System.Windows.Automation.AutomationProperties]::GetName($v) -eq $name }.GetNewClosure(); if ($null -eq $b) { -1 } else { [double]$b.TranslatePoint((New-Object System.Windows.Point(0, 0)), $ui.FixScroll).Y } }
            $r.SheetOrder = (@('The cause this script repairs', 'Confirmed by this run', 'Why it happens', 'How to undo', 'What your security software may report', 'Rights needed', 'Fix script text', 'How to verify') | ForEach-Object { [pscustomobject]@{ N = $_; Y = (& $yOf $_) } } | Sort-Object Y | ForEach-Object { $_.N }) -join ' > '
            $r.SheetOrderMissing = @(@('The cause this script repairs', 'Confirmed by this run', 'How to undo', 'What your security software may report', 'Fix script text', 'How to verify') | Where-Object { (& $yOf $_) -lt 0 }).Count
            $r.SheetConfirmBoxShown = [bool]$ui.TxtFixConfirm.IsVisible
            $r.StatusLive = [string][System.Windows.Automation.AutomationProperties]::GetLiveSetting($ui.TxtFixStatus)
            $r.StatusBefore = [string]$ui.TxtFixStatus.Text
            # --- keyboard only: Enter on the focused primary button copies the script -----------------------------------------------------
            & $clipSet 'before'
            & $press ([System.Windows.Input.Key]::Return)
            $r.ClipAfterEnter = [string](& $clipGet)
            $r.ClipEqualsScript = ($r.ClipAfterEnter -ceq [string]$vm.CopyScript)
            $r.StatusAfterCopy = [string]$ui.TxtFixStatus.Text
            $r.StatusGlyphShown = [bool]$ui.FixStatusGlyph.IsVisible
            $r.StillOpenAfterCopy = [bool]($ui.FixLayer.Visibility -eq 'Visible')
            # Tab stays inside the sheet: twelve steps on, the keyboard is still in it.
            $inside = $true
            foreach ($i in 1..12) {
                $fe = [System.Windows.Input.Keyboard]::FocusedElement
                if ($null -ne $fe) { [void]$fe.MoveFocus((New-Object System.Windows.Input.TraversalRequest([System.Windows.Input.FocusNavigationDirection]::Next))) }
                Wait-MspkiGuiIdle -Rounds 1
                if (-not $ui.FixCard.IsKeyboardFocusWithin) { $inside = $false }
            }
            $r.TabStaysInside = $inside
            # A page shortcut does not reach the page behind the sheet.
            $r.CtrlDigitUsed = [bool](Invoke-MspkiGuiShortcut -Key 'D5' -Ctrl $true -Alt $false -Shift $false)
            $r.TabBehind = [string]$ui.Tabs.SelectedItem.Name
            # --- the other actions, through UI Automation's Invoke pattern -----------------------------------------------------------------
            $invoke = { param($b) (& $peerOf $b).GetPattern([System.Windows.Automation.Peers.PatternInterface]::Invoke).Invoke(); Wait-MspkiGuiIdle -Rounds 3 }
            & $invoke $ui.BtnFixCopyVerify; $r.ClipVerify = ([string](& $clipGet) -ceq [string]$vm.CopyVerify); $r.StatusVerify = [string]$ui.TxtFixStatus.Text
            & $invoke $ui.BtnFixCopyUndo; $r.ClipUndo = ([string](& $clipGet) -ceq [string]$vm.CopyUndo); $r.StatusUndo = [string]$ui.TxtFixStatus.Text
            & $invoke $ui.BtnFixCopyCommand; $r.ClipCommand = ([string](& $clipGet) -ceq [string]$vm.Command); $r.StatusCommand = [string]$ui.TxtFixStatus.Text
            & $invoke $ui.BtnFixSave
            $r.SavedPath = [string]$g.LastFixSave; $r.StatusSave = [string]$ui.TxtFixStatus.Text
            $r.SavedExists = [bool]($r.SavedPath -and (Test-Path -LiteralPath $r.SavedPath -PathType Leaf))
            if ($r.SavedExists) {
                $bytes = [System.IO.File]::ReadAllBytes($r.SavedPath)
                $r.SavedBom = ($bytes.Length -gt 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
                $r.SavedEqualsScript = ([System.IO.File]::ReadAllText($r.SavedPath, [System.Text.Encoding]::UTF8) -ceq [string]$vm.CopyScript)
            }
            # --- Esc closes the sheet and the keyboard is back on the button that opened it -----------------------------------------------
            $r.EscUsed = [bool](Invoke-MspkiGuiShortcut -Key 'Escape' -Ctrl $false -Alt $false -Shift $false); Wait-MspkiGuiIdle -Rounds 3
            $r.ClosedByEsc = [bool]($ui.FixLayer.Visibility -ne 'Visible')
            $r.FocusBackOnOpen = [bool]$open.IsKeyboardFocused
            # --- opening it is one short step of the window's thread (median of five) ------------------------------------------------------
            $times = @(foreach ($i in 1..5) { [void](Open-MspkiGuiFixFinding -FindingId $fid); $ui.FixCard.UpdateLayout(); $t = [double]$g.FixOpenMs; $sw = [System.Diagnostics.Stopwatch]::StartNew(); $ui.FixCard.UpdateLayout(); Wait-MspkiGuiIdle -Rounds 2; [void](Close-MspkiGuiFixSheet); $t })
            $r.OpenMs = [math]::Round(@($times | Sort-Object)[2], 1)
            $whole = @(foreach ($i in 1..5) { $sw = [System.Diagnostics.Stopwatch]::StartNew(); [void](Open-MspkiGuiFixFinding -FindingId $fid); $ui.FixLayer.UpdateLayout(); $ms = $sw.Elapsed.TotalMilliseconds; Wait-MspkiGuiIdle -Rounds 2; [void](Close-MspkiGuiFixSheet); $ms })
            $r.OpenWithLayoutMs = [math]::Round(@($whole | Sort-Object)[2], 1)
            # --- the palette: the command and the finding's own entry ---------------------------------------------------------------------
            $hits = @(Find-MspkiGuiPaletteItem -Query 'fix script' -Items (@($g.PaletteFixed) + @($g.PaletteItems)))
            if (@($g.PaletteFixed).Count -eq 0) { Open-MspkiGuiPalette; Wait-MspkiGuiIdle -Rounds 2; $hits = @(Find-MspkiGuiPaletteItem -Query 'fix script' -Items (@($g.PaletteFixed) + @($g.PaletteItems))); Close-MspkiGuiPalette; Wait-MspkiGuiIdle -Rounds 2 }
            $r.PaletteActions = (@($hits | ForEach-Object { [string]$_.Action }) -join ',')
            $r.PaletteTitles = (@($hits | Select-Object -First 4 | ForEach-Object { [string]$_.Title }) -join ' | ')
            Invoke-MspkiGuiPaletteAction -Action ('fix:' + $fid); & $settle
            $r.PaletteOpensSheet = [bool]($ui.FixLayer.Visibility -eq 'Visible'); $r.PaletteSheetId = [string]$g.FixSheet.FindingId
            [void](Close-MspkiGuiFixSheet)
            Invoke-MspkiGuiCommand -Name 'fixfindings'; & $settle
            $r.CommandFilters = ([bool]$ui.ChipFix.IsChecked -and @($ui.FindingsGrid.Items).Count -eq $g.FixMap.Count -and [string]$ui.Tabs.SelectedItem.Name -eq 'TabFindings')
            Clear-MspkiGuiFilter; & $settle
            # --- the same card wherever a finding is opened: here in the pane of the Objects page -----------------------------------------
            [void](Invoke-MspkiGuiShortcut -Key 'D6' -Ctrl $true -Alt $false -Shift $false); & $settle
            if ($null -eq $ui.ObjHost.Content -or [string]$ui.ObjHost.Content.Kind -eq 'None') { if (@($ui.ObjList.Items).Count -gt 0) { $ui.ObjList.SelectedIndex = 0; & $settle } }
            Invoke-MspkiGuiPaneCommand -HostName 'ObjHost' -Tag $fid; & $settle
            $oc = $ui.ObjHost.Content
            $r.ObjPaneKind = [string]$oc.Kind; $r.ObjPaneCard = $(if ($null -ne $oc.PSObject.Properties['Fix']) { [string]$oc.Fix.State } else { '' })
            Invoke-MspkiGuiPaneCommand -HostName 'ObjHost' -Tag ('fix:' + [string]$vm.Id); & $settle
            $r.ObjPaneOpensSheet = [bool]($ui.FixLayer.Visibility -eq 'Visible')
            [void](Close-MspkiGuiFixSheet)
            # --- guided steps only, nothing to repair, and a passing finding ---------------------------------------------------------------
            foreach ($st in 'Guided', 'NothingToRepair', 'UnderRevision') {
                $id = [string](@($g.FixStates.Keys | Where-Object { [string]$g.FixStates[$_].State -eq $st } | Sort-Object) | Select-Object -First 1)
                if (-not $id) { continue }
                [void](Invoke-MspkiGuiShortcut -Key 'D2' -Ctrl $true -Alt $false -Shift $false); Show-MspkiGuiFinding -Id $id; & $settle
                $c = $ui.FindingHost.Content.Fix
                $r[('Quiet_' + $st)] = '{0}|{1}|{2}' -f [bool]$c.IsQuiet, [bool]$c.IsScript, [string]$c.Say
                $r[('QuietButtons_' + $st)] = @(& $fixButtons $ui.FindingHost).Count
            }
            # --- a removal script (owner decision D25): locked until the name of the retired CA is typed -----------------------------------
            $rid = [string](@($g.FixMap.Keys | Sort-Object | Where-Object { [int]$g.FixMap[$_] -eq 1 -and [bool]@($g.FixStates[$_].Views)[0].IsRemoval }) | Select-Object -First 1)
            $r.Rid = $rid
            [void](Invoke-MspkiGuiShortcut -Key 'D2' -Ctrl $true -Alt $false -Shift $false); Show-MspkiGuiFinding -Id $rid; & $settle
            $r.RmCardText = [string]@($ui.FindingHost.Content.Fix.Rows)[0].RemovalText
            $rmOpen = @(& $fixButtons $ui.FindingHost)[0]
            [void]$rmOpen.Focus(); Wait-MspkiGuiIdle -Rounds 2
            & $press ([System.Windows.Input.Key]::Return); & $settle
            $r.RmOpen = [bool]($ui.FixLayer.Visibility -eq 'Visible')
            $r.RmFocusOnBox = [bool]$ui.TxtFixConfirm.IsKeyboardFocused
            $r.RmBoxShown = [bool]$ui.TxtFixConfirm.IsVisible
            $r.RmBoxName = [string](& $peerOf $ui.TxtFixConfirm).GetName()
            $name = [string]$g.FixSheet.ConfirmName; $r.RmName = $name
            $r.RmCopyOn = [bool]$ui.BtnFixCopy.IsEnabled; $r.RmSaveOn = [bool]$ui.BtnFixSave.IsEnabled; $r.RmCommandOn = [bool]$ui.BtnFixCopyCommand.IsEnabled
            $r.RmVerifyOn = [bool]$ui.BtnFixCopyVerify.IsEnabled
            $r.RmScriptShown = [bool]$ui.TxtFixScript.IsVisible; $r.RmCommandShown = [bool]$ui.TxtFixCommand.IsVisible
            $r.RmBoxesText = ([string]$ui.TxtFixScript.Text + [string]$ui.TxtFixCommand.Text)
            $r.RmHeld = ([string]$g.FixSheet.Script + [string]$g.FixSheet.CopyScript + [string]$g.FixSheet.Command)
            $r.RmMark = [string]$ui.TxtFixConfirmState.Text
            $r.RmPill = [string]$g.FixSheet.RiskPill
            # Nothing in the window holds the script while it is locked: not one text of the sheet's visual tree.
            $marker = [string]@(([string]@($g.FixStates[$rid].Views)[0].Script -split "`r?`n") | Where-Object { $_.Trim().StartsWith('$') -and $_.Trim().Length -gt 30 })[0].Trim()
            $r.RmMarkerOnScreen = @(& { $s2 = New-Object System.Collections.Stack; $s2.Push($ui.FixLayer); while ($s2.Count -gt 0) { $e = $s2.Pop(); if (($e -is [System.Windows.Controls.TextBlock] -or $e -is [System.Windows.Controls.TextBox]) -and ([string]$e.Text).Contains($marker)) { 1 }; if ($e -is [System.Windows.Media.Visual]) { for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $i++) { $s2.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } } } }).Count
            # The actions themselves refuse, whoever calls them.
            & $clipSet 'before-removal'; $savedBefore = [string]$g.LastFixSave
            Invoke-MspkiGuiFixAction -What script; Invoke-MspkiGuiFixAction -What command; Invoke-MspkiGuiFixAction -What save; Wait-MspkiGuiIdle -Rounds 2
            $r.RmClipLocked = [string](& $clipGet); $r.RmStatusLocked = [string]$ui.TxtFixStatus.Text; $r.RmSavedLocked = ([string]$g.LastFixSave -ne $savedBefore)
            # A wrong name changes nothing.
            $value = (& $peerOf $ui.TxtFixConfirm).GetPattern([System.Windows.Automation.Peers.PatternInterface]::Value)
            $value.SetValue($name.Substring(0, $name.Length - 1)); Wait-MspkiGuiIdle -Rounds 3
            $r.RmWrongCopyOn = [bool]$ui.BtnFixCopy.IsEnabled; $r.RmWrongMark = [string]$ui.TxtFixConfirmState.Text; $r.RmWrongHeld = ([string]$g.FixSheet.Script + [string]$g.FixSheet.CopyScript + [string]$g.FixSheet.Command)
            # The name, typed through UI Automation's Value pattern (as a screen reader would): Copy and Save start to work.
            $times = @(foreach ($i in 1..5) { $value.SetValue(''); Wait-MspkiGuiIdle -Rounds 2; $sw = [System.Diagnostics.Stopwatch]::StartNew(); $value.SetValue($name); $ui.FixCard.UpdateLayout(); $ms = $sw.Elapsed.TotalMilliseconds; Wait-MspkiGuiIdle -Rounds 2; $ms })
            $r.RmConfirmMs = [math]::Round(@($times | Sort-Object)[2], 1)
            $r.RmOkCopyOn = [bool]$ui.BtnFixCopy.IsEnabled; $r.RmOkSaveOn = [bool]$ui.BtnFixSave.IsEnabled; $r.RmOkMark = [string]$ui.TxtFixConfirmState.Text; $r.RmOkStatus = [string]$ui.TxtFixStatus.Text
            $r.RmOkScriptShown = [bool]$ui.TxtFixScript.IsVisible; $r.RmOkFocusStays = [bool]$ui.TxtFixConfirm.IsKeyboardFocused
            & $invoke $ui.BtnFixCopy
            $r.RmClipOk = [string](& $clipGet); $r.RmClipEquals = ($r.RmClipOk -ceq [string]$g.FixSheet.CopyScript -and [bool]$r.RmClipOk)
            # One more character: locked again, and the sheet holds no script again.
            $value.SetValue($name + 'x'); Wait-MspkiGuiIdle -Rounds 3
            $r.RmAgainCopyOn = [bool]$ui.BtnFixCopy.IsEnabled; $r.RmAgainHeld = ([string]$g.FixSheet.Script + [string]$g.FixSheet.CopyScript + [string]$g.FixSheet.Command); $r.RmAgainBoxes = ([string]$ui.TxtFixScript.Text + [string]$ui.TxtFixCommand.Text)
            # A confirmation is never carried over: closed and opened again, the box is empty and the sheet is locked.
            $value.SetValue($name); Wait-MspkiGuiIdle -Rounds 2
            [void](Close-MspkiGuiFixSheet); [void](Open-MspkiGuiFixFinding -FindingId $rid); & $settle
            $r.RmReopenBox = [string]$ui.TxtFixConfirm.Text; $r.RmReopenLocked = [bool]$g.FixSheet.Locked; $r.RmReopenCopyOn = [bool]$ui.BtnFixCopy.IsEnabled
            [void](Close-MspkiGuiFixSheet)
            # --- several scripts (owner decision D24): the user chooses by the cause; nothing opens "the first" ---------------------------
            $sid = [string](@($g.FixMap.Keys | Sort-Object | Where-Object { [int]$g.FixMap[$_] -gt 1 }) | Select-Object -First 1)
            $r.Sid = $sid
            Show-MspkiGuiFinding -Id $sid; & $settle
            $sc = $ui.FindingHost.Content.Fix
            $r.SevState = [string]$sc.State; $r.SevHeading = [string]$sc.Heading; $r.SevText = [string]$sc.Text
            $r.SevRepairs = @($sc.Rows | ForEach-Object { [string]$_.Repairs })
            $sevButtons = @(& $fixButtons $ui.FindingHost)
            $r.SevButtons = $sevButtons.Count; $r.SevButtonNames = @($sevButtons | ForEach-Object { [string](& $peerOf $_).GetName() })
            Invoke-MspkiGuiPaletteAction -Action ('fix:' + $sid); & $settle
            $r.SevPaletteOpens = [bool]($ui.FixLayer.Visibility -eq 'Visible')
            $r.SevNoEntryOpens = [bool](Open-MspkiGuiFixFinding -FindingId $sid)
            $second = [string]@($sc.Rows)[1].Id
            Invoke-MspkiGuiPaneCommand -HostName 'FindingHost' -Tag ('fix:' + $second); & $settle
            $r.SevChosenOpens = [bool]($ui.FixLayer.Visibility -eq 'Visible'); $r.SevChosenId = $(if ($null -ne $g.FixSheet) { [string]$g.FixSheet.Id } else { '' }); $r.SevSecond = $second
            $r.SevChosenCause = $(if ($null -ne $g.FixSheet) { [string]$g.FixSheet.RepairsLine } else { '' })
            [void](Close-MspkiGuiFixSheet)
            $pass = @($g.Rows | Where-Object { [string]$_.Status -eq 'Pass' })[0]
            if ($null -ne $pass) { Show-MspkiGuiFinding -Id ([string]$pass.Id); & $settle; $r.PassCard = [bool]$ui.FindingHost.Content.Fix.HasCard }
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

Describe 'B2: where a fix script for a confirmed cause is marked' {
    It 'opened without a Windows message box' { $script:Msg.Count | Should -Be 0 }
    It 'works out in the background which findings have a fix script, and applies the answer in one short step' -Tag 'Perf' {
        # Exactly the three findings whose run confirmed a cause: nothing else of the run is offered a script.
        $script:W.FixMap | Should -Be 'F9501,F9502,F9503'
        $script:W.StatesCount | Should -BeGreaterThan 2
        [double]$script:W.FixApplyMs | Should -BeLessThan (Get-TestPerfBudget 50)
    }
    It 'shows the chip with the count on the Findings page; toggled through UI Automation it shows only those findings' {
        $script:W.ChipVisible | Should -BeTrue
        [int]$script:W.ChipCount | Should -Be @($script:W.FixMap -split ',').Count
        $script:W.RowsFix | Should -Be @($script:W.FixMap -split ',').Count
        $script:W.RowsFixIds | Should -Be $script:W.FixMap
        $script:W.ShowingFix | Should -BeLike 'Showing * of * findings*with a fix script for a confirmed cause'
        $script:W.RowSay | Should -Match ' \((A fix script for a cause this run confirmed|\d+ fix scripts, each for a cause this run confirmed)\)$'
        $script:W.ChipName | Should -Be 'Show only findings with a fix script'
        $script:W.RowsAfterClear | Should -Be $script:W.RowsAll
    }
    It 'marks the action on the Overview and says how many findings have a fix script for a confirmed cause' {
        $script:W.ActionsWithFix | Should -BeGreaterThan 0
        $script:W.FixLineVisible | Should -BeTrue
        $script:W.FixLine | Should -Be '3 findings have a fix script for a cause this run confirmed.'
        $script:W.FixLineName | Should -BeLike '3 findings have a fix script for a cause this run confirmed. Show them'
    }
    It 'has the command and the finding''s own entry in the palette, and the entry opens the screen on that finding' {
        $script:W.PaletteActions | Should -Match 'cmd:fixfindings'
        $script:W.PaletteActions | Should -Match ('fix:' + [regex]::Escape($script:W.Fid))
        $script:W.PaletteTitles | Should -Match 'Fix script: '
        $script:W.PaletteOpensSheet | Should -BeTrue
        $script:W.PaletteSheetId | Should -Be $script:W.Fid
        $script:W.CommandFilters | Should -BeTrue
    }
}

Describe 'D3: what a screen reader hears for a row of the Findings grid' {
    It 'names every row by its status, its target and its message, never by the text of an object' {
        @($script:W.RowPeerNames).Count | Should -BeGreaterThan 0
        foreach ($n in @($script:W.RowPeerNames)) { $n | Should -Not -Match '@\{|System\.|DataRowView'; $n | Should -Match '^[A-Z][A-Za-z ]+: .+\. .+' }
        @($script:W.RowPeerNames)[0] | Should -Be $script:W.RowPeerWant
    }
}

Describe 'B1: the card in a finding''s details, wherever a finding is opened' {
    It 'shows one fix script with the cause it repairs and what the run observed first, and an Open button that has a plain-language name and takes the keyboard' {
        $script:W.CardState | Should -Be 'One'
        $script:W.CardHeading | Should -Be 'Fix script for a confirmed cause'
        $script:W.CardRows | Should -Be 1
        $script:W.CardRepairs | Should -Be 'Repairs: Certificate Services on the CA host is stopped.'
        $script:W.CardConfirmed | Should -BeLike 'Confirmed by this run: The state of Certificate Services was read on the CA host*: Stopped.'
        $script:W.CardCauseFirst | Should -BeTrue
        $script:W.OpenButtonName | Should -BeLike 'Open the fix script that repairs this cause: Certificate Services on the CA host is stopped. Script: *'
        $script:W.OpenButtonFocused | Should -BeTrue
    }
    It 'shows several fix scripts as a list to choose from by cause, and never opens "the first" (owner decision D24)' {
        $script:W.SevState | Should -Be 'Several'
        $script:W.SevHeading | Should -Be '2 fix scripts, each for a cause this run confirmed'
        $script:W.SevText | Should -Be 'Choose by the cause each one repairs. Nothing is chosen for you.'
        @($script:W.SevRepairs).Count | Should -Be 2
        @($script:W.SevRepairs | Select-Object -Unique).Count | Should -Be 2
        $script:W.SevButtons | Should -Be 2
        foreach ($n in @($script:W.SevButtonNames)) { $n | Should -BeLike 'Open the fix script that repairs this cause: *' }
        @($script:W.SevButtonNames | Select-Object -Unique).Count | Should -Be 2
        $script:W.SevPaletteOpens | Should -BeFalse
        $script:W.SevNoEntryOpens | Should -BeFalse
        $script:W.SevChosenOpens | Should -BeTrue
        $script:W.SevChosenId | Should -Be $script:W.SevSecond
        $script:W.SevChosenCause | Should -Be @($script:W.SevRepairs)[1]
    }
    It 'shows the same card in the pane of another page, and opens the screen from there' {
        $script:W.ObjPaneKind | Should -Be 'Finding'
        $script:W.ObjPaneCard | Should -Be 'One'
        $script:W.ObjPaneOpensSheet | Should -BeTrue
    }
    It 'shows a quiet line and no button for guided steps only, a script under revision and nothing to repair, and no card for a passing finding' {
        $script:W.Quiet_Guided | Should -BeLike 'True|False|No fix script is offered for this finding.*Follow the guided steps below.'
        $script:W.QuietButtons_Guided | Should -Be 0
        $script:W.Quiet_UnderRevision | Should -Be 'True|False|No fix script is offered for this finding. A proven script for this problem is being revised. Use the guided steps below.'
        $script:W.QuietButtons_UnderRevision | Should -Be 0
        $script:W.Quiet_NothingToRepair | Should -BeLike 'True|False|Nothing to repair.*'
        $script:W.QuietButtons_NothingToRepair | Should -Be 0
        $script:W.PassCard | Should -BeFalse
    }
}

Describe 'B3, B5: the fix-script screen, by keyboard alone' {
    It 'opens with Enter on the card''s button, with the keyboard on Copy script' {
        $script:W.SheetOpen | Should -BeTrue
        $script:W.SheetTitle | Should -Not -BeNullOrEmpty
        $script:W.SheetFocusOnCopy | Should -BeTrue
    }
    It 'names every control in plain language' {
        @($script:W.SheetBad) -join "`n" | Should -BeNullOrEmpty
        $n = @($script:W.SheetNames) -join "`n"
        foreach ($want in 'Copy the fix script', 'Copy the verify steps', 'Copy the undo steps', 'Save the fix script as a file in the run folder', 'Close the fix script', 'Copy the command line', 'Fix script text', 'Command line to run the script', 'The cause this script repairs', 'Confirmed by this run', 'Why it happens', 'How to verify', 'How to undo', 'What your security software may report') { $n | Should -Match ([regex]::Escape($want)) -Because $want }
        $script:W.StatusLive | Should -Be 'Polite'
        $script:W.StatusBefore | Should -BeLike 'This tool never runs a script*'
    }
    It 'says the cause first, and risk, undo and the security note before the script (AUDIT-6A A6A-16, AUDIT-6B A6B-17)' {
        $script:W.SheetOrderMissing | Should -Be 0
        $script:W.SheetOrder | Should -Be 'The cause this script repairs > Confirmed by this run > Why it happens > How to undo > What your security software may report > Rights needed > Fix script text > How to verify'
        # A repair script has no confirmation box.
        $script:W.SheetConfirmBoxShown | Should -BeFalse
    }
    It 'copies the script with Enter, exactly as the model builds it, and answers in the sheet' {
        $script:W.ClipEqualsScript | Should -BeTrue
        $script:W.ClipAfterEnter | Should -BeLike '# MSPKI Health Check: fix script*never run by the tool*# Finding: *# Repairs this cause: *# Confirmed by this run: *# Catalog entry: RP-*# Security software: *# 1. Precheck*'
        $script:W.StatusAfterCopy | Should -BeLike ('Copied the script ({0} lines).*' -f $script:W.VmLines)
        if ($script:W.VmLeft -gt 0) { $script:W.StatusAfterCopy | Should -BeLike '*still to fill.' }
        $script:W.StatusGlyphShown | Should -BeTrue
        $script:W.StillOpenAfterCopy | Should -BeTrue
    }
    It 'keeps Tab inside the sheet and page shortcuts away from the page behind it' {
        $script:W.TabStaysInside | Should -BeTrue
        $script:W.CtrlDigitUsed | Should -BeFalse
        $script:W.TabBehind | Should -Be 'TabFindings'
    }
    It 'copies the verify steps, the undo steps and the command line, each with its own answer' {
        $script:W.ClipVerify | Should -BeTrue; $script:W.StatusVerify | Should -Be 'Copied the verify steps.'
        $script:W.ClipUndo | Should -BeTrue; $script:W.StatusUndo | Should -Be 'Copied the undo steps.'
        $script:W.ClipCommand | Should -BeTrue; $script:W.StatusCommand | Should -BeLike 'Copied the command line.*'
    }
    It 'saves the same text as a .ps1 file under the run folder, says where, and does nothing else with it' {
        $script:W.SavedExists | Should -BeTrue
        $script:W.SavedPath | Should -BeLike ((Join-Path $script:OutRoot 'estate\fix-scripts\Fix-') + '*.ps1')
        $script:W.SavedBom | Should -BeTrue
        $script:W.SavedEqualsScript | Should -BeTrue
        $script:W.StatusSave | Should -BeLike ('Saved to {0}. It was not opened and not run.*' -f $script:W.SavedPath)
    }
    It 'closes with Esc and puts the keyboard back on the button that opened it' {
        $script:W.EscUsed | Should -BeTrue
        $script:W.ClosedByEsc | Should -BeTrue
        $script:W.FocusBackOnOpen | Should -BeTrue
    }
    It 'answers the confirmation box in one short step of the window''s thread (the 50 ms rule; median of five, layout included)' -Tag 'Perf' {
        ('Removal confirmation: {0} ms from the typed name to the unlocked sheet' -f $script:W.RmConfirmMs) | Write-Host
        [double]$script:W.RmConfirmMs | Should -BeLessThan (Get-TestPerfBudget 50)
    }
    It 'opens in one short step of the window''s thread (the 50 ms rule; median of five, layout included)' -Tag 'Perf' {
        ('Fix-script screen: open {0} ms (model and binding), {1} ms with layout; background job {2} ms; applying its answer {3:N1} ms' -f $script:W.OpenMs, $script:W.OpenWithLayoutMs, $script:W.FixJobMs, $script:W.FixApplyMs) | Write-Host
        [double]$script:W.OpenMs | Should -BeLessThan (Get-TestPerfBudget 50)
        [double]$script:W.OpenWithLayoutMs | Should -BeLessThan (Get-TestPerfBudget 50)
    }
}

Describe 'D25: a removal script in the window' {
    It 'says on the card that it is a removal script' {
        $script:W.Rid | Should -Be 'F9502'
        $script:W.RmCardText | Should -Be 'Removal script: you confirm in words that the earlier installation of the CA is retired before it can be copied.'
    }
    It 'opens locked, with the keyboard in the confirmation box, which has a plain-language name' {
        $script:W.RmOpen | Should -BeTrue
        $script:W.RmBoxShown | Should -BeTrue
        $script:W.RmFocusOnBox | Should -BeTrue
        $script:W.RmBoxName | Should -Be ('Name of the CA. Type {0} to confirm that the earlier installation of {0} is retired.' -f $script:W.RmName)
        $script:W.RmName | Should -Be 'Example Issuing CA 01'
        $script:W.RmMark | Should -Be 'Not confirmed yet. Copy and Save are off.'
        $script:W.RmPill | Should -Be 'Removal: High risk'
    }
    It 'has Copy script, Copy command line and Save off, and holds no script text anywhere in the window' {
        $script:W.RmCopyOn | Should -BeFalse; $script:W.RmSaveOn | Should -BeFalse; $script:W.RmCommandOn | Should -BeFalse
        # The verify and undo steps are not the script: they stay readable.
        $script:W.RmVerifyOn | Should -BeTrue
        $script:W.RmScriptShown | Should -BeFalse; $script:W.RmCommandShown | Should -BeFalse
        $script:W.RmBoxesText | Should -BeNullOrEmpty
        $script:W.RmHeld | Should -BeNullOrEmpty
        $script:W.RmMarkerOnScreen | Should -Be 0
    }
    It 'refuses the three actions themselves while locked: nothing on the clipboard, no file, and it says why' {
        $script:W.RmClipLocked | Should -Be 'before-removal'
        $script:W.RmSavedLocked | Should -BeFalse
        $script:W.RmStatusLocked | Should -Be ('Nothing was copied or saved. This is a removal script: first type the name of the CA ({0}) in the box that confirms the retirement.' -f $script:W.RmName)
    }
    It 'stays locked for a name that is not the CA''s' {
        $script:W.RmWrongCopyOn | Should -BeFalse
        $script:W.RmWrongHeld | Should -BeNullOrEmpty
        $script:W.RmWrongMark | Should -Be 'That is not the name of the CA. Copy and Save are off.'
    }
    It 'unlocks when the name is typed, says so, keeps the keyboard in the box, and then copies the script' {
        $script:W.RmOkCopyOn | Should -BeTrue; $script:W.RmOkSaveOn | Should -BeTrue
        $script:W.RmOkScriptShown | Should -BeTrue
        $script:W.RmOkFocusStays | Should -BeTrue
        $script:W.RmOkMark | Should -Be ('You confirmed that the earlier installation of {0} is retired. Copy and Save now work.' -f $script:W.RmName)
        $script:W.RmOkStatus | Should -Be $script:W.RmOkMark
        $script:W.RmClipEquals | Should -BeTrue
        $script:W.RmClipOk | Should -Match 'REMOVAL SCRIPT\. The window released this text only after the name of the CA was typed to confirm that the earlier installation of Example Issuing CA 01 is retired\.'
    }
    It 'locks again as soon as the text changes, and never carries a confirmation over to the next time the screen opens' {
        $script:W.RmAgainCopyOn | Should -BeFalse
        $script:W.RmAgainHeld | Should -BeNullOrEmpty
        $script:W.RmAgainBoxes | Should -BeNullOrEmpty
        $script:W.RmReopenBox | Should -BeNullOrEmpty
        $script:W.RmReopenLocked | Should -BeTrue
        $script:W.RmReopenCopyOn | Should -BeFalse
    }
}
