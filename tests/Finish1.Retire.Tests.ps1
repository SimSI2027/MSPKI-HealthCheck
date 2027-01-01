# FINISH-1 Part C: the "Decommission readiness" view of the "CAs and templates" page (docs/GUI-DESIGN.md section 15): "Can I retire
# this CA?". Pure model first (every state), then the real window: the link in a CA's pane, the palette entry, Back, the links to the
# evidence, Copy, Explain mode, accessible names and the 50 ms rule. Example names only; runs are written to TestDrive.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiSummary.ps1', 'GuiPalette.ps1', 'GuiPki.ps1') { . (Join-Path $script:GuiFolder $f) }
    $script:Kb = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\Decommission.psd1')
    $script:Row = [pscustomobject]@{ Key = 'ca:example issuing ca 01'; Name = 'Example Issuing CA 01'; CAName = 'Example Issuing CA 01'; Glyph = 'G'; Kind = 'Issuing'; KindText = 'Enterprise subordinate CA' }
    $script:Item = { param($k, $n, $d, $b) [pscustomobject]@{ Kind = $k; Name = $n; Detail = $d; Blocking = $b } }
    $script:Entry = {
        param([string]$Verdict, [object[]]$Items = @(), [string[]]$NotChecked = @('Certificates held on other computers and devices, and Group Policy settings that name its templates (for example Remote Desktop), are not read by this tool: the issued-certificate inventory is the list to work from.'))
        [pscustomobject]@{ SchemaVersion = 1; Requested = @(); CAs = @([pscustomobject]@{ CA = 'Example Issuing CA 01'; Host = 'ca01.corp.example.test'; Enterprise = $true; Verdict = $Verdict
                    VerdictText = [string]$script:Kb.Verdicts[$Verdict].Text; Meaning = [string]$script:Kb.Verdicts[$Verdict].Meaning; Reasons = @(); Items = @($Items); NotChecked = @($NotChecked) }) }
    }
    $script:Pane = { param($Readiness, [hashtable]$Extra = @{}) Get-MspkiGuiRetirePane -Row $script:Row -Readiness $Readiness -Knowledge $script:Kb @Extra }
}

Describe 'Decommission readiness: FIX-6 D5 wording' {
    It 'names each certificate on this computer by its subject, not "Certificate" again and again' {
        $items = @((& $script:Item 'LocalCertificates' 'CN=web01.corp.example.test' 'until 2027-02-03, LocalMachine\My' $true), (& $script:Item 'LocalCertificates' 'CN=web02.corp.example.test' 'until 2027-03-01, LocalMachine\My' $true))
        $p = & $script:Pane (& $script:Entry 'NotReady' $items)
        $names = @($p.Sections | ForEach-Object { @($_.Facts) } | Where-Object { $null -ne $_ } | ForEach-Object { [string]$_.Name })
        # GUI-7 W-15: by its common name (the label column is narrow and "CN=" broke the name in the middle); the whole subject is in the value.
        $names | Should -Contain 'web01.corp.example.test'
        $names | Should -Contain 'web02.corp.example.test'
        @($names | Where-Object { $_ -eq 'Certificate' }).Count | Should -Be 0
    }
}

Describe 'Decommission readiness: the pane model (pure), every state' {
    It 'not ready: the verdict in words, the blocking items by kind with their advice, then the clean-up, then what was not checked' {
        $items = @(
            (& $script:Item 'ValidCertificates' '212 valid certificate(s)' 'By template: Example-WebServer 200 (until 2028-01-01); Example-User 12 (until 2027-06-01). The last one expires on 2028-01-01.' $true),
            (& $script:Item 'TemplatesOnlyHere' '2 template(s)' 'Example-User, Example-WebServer' $true),
            (& $script:Item 'Services' 'Online Responder for this CA' 'http://ocsp.pki.example.test/ocsp' $true),
            (& $script:Item 'DirectoryEntries' 'AIA object' '1 certificate(s). Keep it until 2028-01-01 (the last valid certificate it issued expires).' $false)
        )
        $p = & $script:Pane (& $script:Entry 'NotReady' $items)
        $p.Kind | Should -Be 'Pki'; $p.Sub | Should -Be 'Retire'; $p.Key | Should -Be 'pkiretire:ca:example issuing ca 01'
        $p.State | Should -Be 'NotReady'
        $p.Title | Should -Be 'Can Example Issuing CA 01 be retired?'
        $p.TypeText | Should -Be 'Decommission readiness'
        # The verdict is text (not colour only) and the first pill.
        $p.Pills[0].Text | Should -Be 'Not ready'
        $p.Note | Should -Match 'Something still depends on this CA'
        $p.Note | Should -Match 'changes nothing'
        $titles = @($p.Sections | ForEach-Object { $_.Title })
        ($titles -join ' | ') | Should -Be 'Valid certificates it issued (blocks retirement) | Templates that only this CA publishes (blocks retirement) | Services that depend on this CA or run on its host (blocks retirement) | Directory entries that name it (clean-up after the retirement) | What could not be checked | How a retirement goes'
        # Each item links to its evidence: the issued certificates of this CA, each template.
        $p.Sections[0].Links[0].Tag | Should -Be 'pkiiss:Example Issuing CA 01'
        (@($p.Sections[1].Links | ForEach-Object { $_.Tag }) -join ',') | Should -Be 'tpl:Example-User,tpl:Example-WebServer'
        $p.Sections[0].More | Should -Be $script:Kb.Kinds.ValidCertificates.Advice
        # The valid certificates as a list: the count, the last expiry, one line per template.
        (@($p.Sections[0].Facts | ForEach-Object { '{0}={1}' -f $_.Name, $_.Value }) -join ' | ') | Should -Be 'Valid now=212 certificates | Last expiry=2028-01-01 | Example-WebServer=200, the last until 2028-01-01 | Example-User=12, the last until 2027-06-01'
        ($p.Sections[3].Facts[0].Value) | Should -Match 'Keep it until 2028-01-01'
        $p.HasEntity | Should -BeFalse; $p.HasMap | Should -BeFalse; $p.HasRetire | Should -BeFalse
        $p.CopyText | Should -Match 'Verdict: Not ready'
        $p.CopyText | Should -Match 'Example-WebServer'
    }
    It 'a service item links to the finding that saw the service' {
        $rows = @{ 'F-OCSP-1' = [pscustomobject]@{ Finding = [pscustomobject]@{ Id = 'F-OCSP-1'; Category = 'OCSP'; Status = 'Pass'; StatusCode = 'OK'; Target = 'ocsp.pki.example.test'; Endpoint = 'http://ocsp.pki.example.test/ocsp'; Message = 'The responder answered.' } } }
        $p = & $script:Pane (& $script:Entry 'NotReady' @((& $script:Item 'Services' 'Online Responder for this CA' 'http://ocsp.pki.example.test/ocsp' $true))) @{ RowById = $rows }
        $p.Sections[0].Findings.Count | Should -Be 1
        $p.Sections[0].Findings[0].Id | Should -Be 'F-OCSP-1'
        $p.Sections[0].Findings[0].CanOpen | Should -BeTrue
        # (A loop over the findings once overwrote the CA's row: the view then had no key, and Back and the palette lost their place.)
        $p.Key | Should -Be 'pkiretire:ca:example issuing ca 01'
        $p.Title | Should -Be 'Can Example Issuing CA 01 be retired?'
    }
    It 'partial: a part that was not read is named with its state and the one action that closes the gap' -ForEach @(
        @{ Line = 'The certificates it issued: the issued-certificate inventory of this CA was not read (PermissionDenied).'; State = 'Needs rights'; Action = 'as an account that has the Read permission on the CA Example Issuing CA 01' }
        @{ Line = 'The certificates it issued: the issued-certificate inventory of this CA was not read (Unsupported).'; State = 'Component missing'; Action = 'on a computer that has the CA database reader' }
        @{ Line = 'The certificates it issued: the issued-certificate inventory was not asked for (run with -IncludeIssuedCertificates on a computer with the CA database reader, as an account that may read the CA).'; State = 'Not asked for'; Action = 'Also read what each CA has issued' }
        @{ Line = 'The certificates it issued: it is not an Enterprise CA of this forest, so its database cannot be read from here (look on the CA itself).'; State = 'Not readable from here'; Action = 'on the CA itself' }
    ) {
        $p = & $script:Pane (& $script:Entry 'ReadyExcept' @() @($Line, 'Certificates held on other computers and devices, and Group Policy settings that name its templates (for example Remote Desktop), are not read by this tool: the issued-certificate inventory is the list to work from.'))
        $p.State | Should -Be 'ReadyExcept'
        $p.Partial | Should -BeTrue
        # A second pill says that a part is missing: the verdict never stands alone when the run saw less.
        (@($p.Pills | ForEach-Object { $_.Text }) -join ' | ') | Should -Be 'Ready except for the listed items | 1 part not checked'
        $sec = @($p.Sections | Where-Object { $_.Title -eq 'What could not be checked' })[0]
        $sec.Facts[0].Name | Should -Be $State
        $sec.Facts[0].Value | Should -Match ([regex]::Escape($Action))
        # No parameter name on screen: users only ever use the window.
        $sec.Facts[0].Value | Should -Not -Match '-IncludeIssuedCertificates'
        $sec.Facts[1].Name | Should -Be 'Outside this tool'
    }
    It 'nothing found: says so, and still lists what this tool cannot see' {
        $p = & $script:Pane (& $script:Entry 'NothingFound')
        $p.State | Should -Be 'NothingFound'; $p.Partial | Should -BeFalse
        $p.Pills.Count | Should -Be 1; $p.Pills[0].Text | Should -Be 'Nothing found'
        ($p.Sections | ForEach-Object { $_.Title }) -join ' | ' | Should -Be 'What this run found | What could not be checked | How a retirement goes'
        $p.Sections[0].Text | Should -Match 'found nothing that depends on this CA'
    }
    It 'empty: a result without the readiness (an older version) says why and what to do, and gives no verdict' {
        $p = & $script:Pane $null
        $p.State | Should -Be 'NotInResult'
        $p.Pills[0].Text | Should -Be 'Not worked out'
        $p.Note | Should -Match 'older version'
        $p.Sections.Count | Should -Be 1
        $p.Sections[0].Text | Should -Match 'Run the health check again'
    }
    It 'empty: a run that was asked about other CAs only says which' {
        $rd = & $script:Entry 'NothingFound'
        $rd.CAs[0].CA = 'Example Root CA'; $rd.Requested = @('Example Root CA')
        $p = & $script:Pane $rd
        $p.State | Should -Be 'NotAsked'
        $p.Note | Should -Match 'Example Root CA'
    }
    It 'empty: a run that worked it out for all of its CAs says that this CA is not among them, never "asked about all CAs only" (FINISH-1 D3)' {
        # Seen in the real window: "This run was asked about these CAs only: all CAs of the run. It did not work out whether <root> can be
        # retired.", with the advice to run again, which changes nothing for a CA the run holds no data on.
        $rd = & $script:Entry 'NothingFound'
        $rd.CAs[0].CA = 'Another CA 01'; $rd.Requested = 'all CAs of the run'
        $p = & $script:Pane $rd
        $p.State | Should -Be 'NotCovered'
        $p.Pills[0].Text | Should -Be 'Not worked out'
        $p.Note | Should -Not -Match 'asked about these CAs only'
        $p.Note | Should -Match 'worked the answer out for 1 CA: '
        $p.Note | Should -Match 'is not one of them'
        $p.Sections.Count | Should -Be 1
        $p.Sections[0].Text | Should -Match 'Running the health check again will not change this'
        $p.Sections[0].Text | Should -Not -Match 'Run the health check again from this window'
    }
    It 'a CA has a palette entry "Can <name> be retired?"; an unknown issuer has none' {
        $view = [pscustomobject]@{ Rows = @($script:Row, [pscustomobject]@{ Key = 'unknown:x'; Name = 'X'; CAName = ''; Glyph = 'G'; Kind = 'UnknownIssuer'; KindText = 'Unknown issuer' }) }
        $items = @(Get-MspkiGuiPkiPaletteItem -View $view -Matrix $null)
        $retire = @($items | Where-Object { [string]$_.Action -like 'pki:retire:*' })
        $retire.Count | Should -Be 1
        $retire[0].Title | Should -Be 'Can Example Issuing CA 01 be retired?'
        $retire[0].Action | Should -Be 'pki:retire:ca:example issuing ca 01'
    }
}
Describe 'Decommission readiness: the real window (keyboard routes, links, Copy, Explain mode, the 50 ms rule)' {
    BeforeAll {
        . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
        $folder = Join-Path $TestDrive 'out\estate'
        [void][System.IO.Directory]::CreateDirectory($folder)
        $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
        $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 60
        $script:Ready = $doc.Inventory.DecommissionReadiness
        $run = Join-Path $folder 'results.json'
        [System.IO.File]::WriteAllText($run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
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
                # The clipboard is shared with the desktop: another program may hold it for a moment, so reading is tried a few times.
                $clip = { $t = ''; foreach ($try in 1..20) { try { $t = [string][System.Windows.Clipboard]::GetText(); break } catch { $t = 'CLIPBOARD: ' + $_.Exception.Message; Start-Sleep -Milliseconds 100 } }; $t }
                $r = [ordered]@{}
                $paneOf = { $c = $ui.PkiHost.Content; if ($null -eq $c) { $null } else { [pscustomobject]@{ Sub = [string]$c.Sub; Key = [string]$c.Key; Title = [string]$c.Title; State = [string]$c.State; CanGoBack = [bool]$c.CanGoBack; BackText = [string]$c.BackText; Pills = (@($c.Pills | ForEach-Object { $_.Text }) -join ' | '); Sections = (@($c.Sections | ForEach-Object { $_.Title }) -join ' | ') } } }
                $find = {
                    # Every element of a kind under the pane, by a test.
                    param($root, [scriptblock]$test)
                    $out = New-Object System.Collections.ArrayList; $st = New-Object System.Collections.Stack; $st.Push($root)
                    while ($st.Count -gt 0) { $v = $st.Pop(); if (& $test $v) { [void]$out.Add($v) }; for ($i = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v) - 1; $i -ge 0; $i--) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($v, $i)) } }
                    $out.ToArray()
                }
                Select-MspkiGuiTab -Index 9; & $settle
                $rows = @($g.Pki.View.Rows | Where-Object { $_.Enterprise })
                $r.CaCount = $rows.Count
                $ca = $rows[0]
                # 1. From the CA's pane: the link "Can I retire this CA?".
                $ui.PkiHierList.SelectedItem = $ca; & $settle
                $r.CaPaneRetireTag = [string]$ui.PkiHost.Content.RetireTag
                $btn = @(& $find $ui.PkiHost { param($v) $v -is [System.Windows.Controls.Button] -and [string]$v.Tag -like 'pkiretire:*' })
                $r.LinkCount = $btn.Count
                if ($btn.Count -gt 0) { $r.LinkName = [System.Windows.Automation.AutomationProperties]::GetName($btn[0]); $r.LinkVisible = [bool]$btn[0].IsVisible; $r.LinkTabStop = ([bool]$btn[0].IsTabStop -and [bool]$btn[0].Focusable) }
                Invoke-MspkiGuiPkiPaneCommand -Tag ([string]$ui.PkiHost.Content.RetireTag); & $settle
                $r.FromLink = & $paneOf
                $r.CopyModel = [string]$ui.PkiHost.Content.CopyText
                # What UI Automation reads: the title by its id, the verdict pill as text.
                $title = @(& $find $ui.PkiHost { param($v) $v -is [System.Windows.Controls.TextBlock] -and [System.Windows.Automation.AutomationProperties]::GetAutomationId($v) -eq 'PkiPaneTitle' })
                $r.TitleRead = $(if ($title.Count -gt 0) { [string]$title[0].Text } else { '' })
                $texts = @(& $find $ui.PkiHost { param($v) $v -is [System.Windows.Controls.TextBlock] -and $v.IsVisible -and [string]$v.Text })
                $r.VerdictOnScreen = (@($texts | Where-Object { [string]$_.Text -eq [string]$ui.PkiHost.Content.Verdict }).Count -gt 0)
                $r.NamelessButtons = @(& $find $ui.PkiHost { param($v) $v -is [System.Windows.Controls.Button] -and $v.IsVisible -and -not [System.Windows.Automation.AutomationProperties]::GetName($v) }).Count
                # 2. Copy.
                try { [System.Windows.Clipboard]::Clear() } catch { $null = $_ }
                Invoke-MspkiGuiPkiPaneCommand -Tag 'Copy'; & $settle
                $r.Clipboard = (& $clip)
                # 3. Explain mode marks the PKI terms of the view.
                Set-MspkiGuiExplainMode -On $true; & $settle
                $inPane = 0
                foreach ($k in @($g.ExplainSaved.Keys)) { $p = $k; while ($null -ne $p -and -not [object]::ReferenceEquals($p, $ui.PkiHost)) { $p = [System.Windows.Media.VisualTreeHelper]::GetParent($p) }; if ($null -ne $p) { $inPane++ } }
                $r.ExplainInPane = $inPane
                Set-MspkiGuiExplainMode -On $false; & $settle
                # 4. A link to the evidence: a template (Back returns to the readiness), the issued certificates of this CA.
                # What the model lists is on the screen: every link of the view is a button a user can reach.
                $r.LinksInModel = @($ui.PkiHost.Content.Sections | ForEach-Object { $_.Links } | Where-Object { $null -ne $_ }).Count
                $r.LinksOnScreen = @(& $find $ui.PkiHost { param($v) $v -is [System.Windows.Controls.Button] -and [string]$v.Tag -match '^(tpl|pkica|pkiiss):' }).Count
                $r.SectionsOnScreen = @($texts | Where-Object { [string]$_.Text -match '\((blocks retirement|clean-up after the retirement)\)$' }).Count
                $tpl = @($ui.PkiHost.Content.Sections | ForEach-Object { $_.Links } | Where-Object { [string]$_.Tag -like 'tpl:*' })[0]
                if ($null -ne $tpl) {
                    Invoke-MspkiGuiPkiPaneCommand -Tag ([string]$tpl.Tag); & $settle
                    $r.TemplatePane = & $paneOf
                    Invoke-MspkiGuiPkiPaneCommand -Tag 'Back'; & $settle
                    $r.BackFromTemplate = & $paneOf
                }
                Invoke-MspkiGuiPkiPaneCommand -Tag 'Back'; & $settle
                $r.BackToCa = & $paneOf
                # 4b. A list of more than ten links (shown ten at once, the rest in later short steps) is on the screen in full.
                $many = [pscustomobject]@{ Requested = @(); CAs = @([pscustomobject]@{ CA = [string]$ca.CAName; Host = ''; Enterprise = $true; Verdict = 'NotReady'; VerdictText = 'Not ready'; Meaning = 'Something still depends on this CA.'; Reasons = @()
                            Items = @([pscustomobject]@{ Kind = 'TemplatesOnlyHere'; Name = '14 template(s)'; Detail = ((1..14 | ForEach-Object { 'Example-T{0:00}' -f $_ }) -join ', '); Blocking = $true }); NotChecked = @() }) }
                Set-MspkiGuiPkiPaneContent -Pane (Get-MspkiGuiRetirePane -Row $ca -Readiness $many); & $settle
                $r.ManyLinks = @(& $find $ui.PkiHost { param($v) $v -is [System.Windows.Controls.Button] -and [string]$v.Tag -like 'tpl:Example-T*' }).Count
                $ui.PkiHierList.SelectedItem = $null; $ui.PkiHierList.SelectedItem = $ca; & $settle
                # 5. From the palette, for every CA: the view, with Back to the CA; and the 50 ms rule on every show.
                $times = New-Object System.Collections.ArrayList; $states = New-Object System.Collections.ArrayList
                foreach ($row in $rows) {
                    Invoke-MspkiGuiPaletteAction -Action ('pki:retire:' + [string]$row.Key); & $settle
                    $c = $ui.PkiHost.Content
                    [void]$states.Add(('{0}={1}/{2}/{3}' -f [string]$row.Name, [string]$c.Sub, [string]$c.State, [string]$c.BackText))
                }
                $r.PaletteStates = $states.ToArray()
                $r.PaletteSelected = [string]$ui.PkiHierList.SelectedItem.Name
                $r.PaletteMode = Get-MspkiGuiPkiMode
                # The 50 ms rule (FIX-12, prompt item 9): for every CA, the show and the layout that follows are each timed once as a warm-up
                # (not counted) and then five times; the median of the five is held to the rule (a single sample on a shared desktop failed the
                # same way before GUI-7).
                . (Join-Path $folder '..\..\tests\TestTiming.ps1')
                $medians = New-Object System.Collections.ArrayList
                foreach ($row in $rows) {
                    $show = New-Object System.Collections.ArrayList; $lay = New-Object System.Collections.ArrayList
                    foreach ($i in 0..5) {
                        Show-MspkiGuiPkiPane -Tag ('pkica:' + [string]$row.Key); Wait-MspkiGuiIdle -Rounds 1; Clear-TestTimingMemory
                        $sw = [Diagnostics.Stopwatch]::StartNew()
                        Show-MspkiGuiPkiPane -Tag ('pkiretire:' + [string]$row.Key) -Push
                        $ms = [double]$sw.Elapsed.TotalMilliseconds
                        # The layout and the first drawing of the new pane are one step of the window's thread too.
                        $sw2 = [Diagnostics.Stopwatch]::StartNew(); $win.UpdateLayout(); $ms2 = [double]$sw2.Elapsed.TotalMilliseconds
                        [void]$times.Add($ms); [void]$times.Add($ms2)
                        if ($i -gt 0) { [void]$show.Add($ms); [void]$lay.Add($ms2) }
                        Wait-MspkiGuiIdle -Rounds 1
                    }
                    [void]$medians.Add([pscustomobject]@{ Step = ('show the readiness of {0}' -f [string]$row.Name); Ms = @($show | Sort-Object)[2] })
                    [void]$medians.Add([pscustomobject]@{ Step = ('lay out the readiness of {0}' -f [string]$row.Name); Ms = @($lay | Sort-Object)[2] })
                }
                $r.Times = $times.ToArray()
                $r.Medians = $medians.ToArray()
                $r.RowCount = @($rows).Count
                # 6. The issued certificates of a CA that has valid ones.
                $withValid = @($rows | Where-Object { $n = [string]$_.CAName; @($g.Data.Inventory.DecommissionReadiness.CAs | Where-Object { $_.CA -eq $n -and @($_.Items | Where-Object { $_.Kind -eq 'ValidCertificates' }).Count -gt 0 }).Count -gt 0 })[0]
                if ($null -ne $withValid) {
                    Show-MspkiGuiPkiPane -Tag ('pkiretire:' + [string]$withValid.Key); & $settle
                    Invoke-MspkiGuiPkiPaneCommand -Tag ('pkiiss:' + [string]$withValid.CAName); & $settle
                    $r.IssuedMode = Get-MspkiGuiPkiMode
                    $r.IssuedCa = [string]$ui.FltPkiIssuedCa.SelectedItem
                    $r.IssuedWanted = [string]$withValid.CAName
                    $r.IssuedRows = [int]$ui.PkiIssuedGrid.Items.Count
                    $r.IssuedOther = @($ui.PkiIssuedGrid.Items | Where-Object { [string]$_['CA'] -ne [string]$withValid.CAName }).Count
                }
                # 7. A results file without the readiness (an older version): the view says so and gives no verdict.
                Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
                $g.Data.Inventory.PSObject.Properties.Remove('DecommissionReadiness')
                Show-MspkiGuiPkiPane -Tag ('pkiretire:' + [string]$ca.Key); & $settle
                $r.Older = & $paneOf
                $win.Close()
                [pscustomobject]$r
            }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument((Join-Path $TestDrive 'out')).AddArgument($run)
        try {
            $out = @((Invoke-TestStaWindow -PowerShell $ps))
            if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
        }
        finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
        $script:W = @($out | Where-Object { $_ -isnot [string] })[-1]
        $script:Msg = @($out | Where-Object { $_ -is [string] })
        ('palette: {0}' -f ($script:W.PaletteStates -join '; ')) | Write-Host
        ('from link: {0}' -f (($script:W.FromLink | Format-List | Out-String -Width 400).Trim() -replace '\s*\r?\n\s*', '; ')) | Write-Host
        $t = @($script:W.Times | Sort-Object)
        ('readiness pane: {0} samples, median {1:N0} ms, worst {2:N0} ms' -f $t.Count, $t[[int][math]::Floor($t.Count / 2)], $t[-1]) | Write-Host
    }
    It 'the sample holds the readiness of every CA, as a run writes it, and no Windows message box opened' {
        $script:Msg.Count | Should -Be 0
        @($script:Ready.CAs).Count | Should -BeGreaterThan 1
        $script:W.CaCount | Should -BeGreaterThan 1
    }
    It 'a CA''s pane has the link "Can I retire this CA?", reachable by keyboard and named for a screen reader' {
        $script:W.CaPaneRetireTag | Should -Match '^pkiretire:.+'
        $script:W.FromLink.Key | Should -Be $script:W.CaPaneRetireTag
        $script:W.LinkCount | Should -Be 1
        $script:W.LinkVisible | Should -BeTrue
        $script:W.LinkTabStop | Should -BeTrue
        $script:W.LinkName | Should -Be 'Can I retire this CA? Decommission readiness'
    }
    It 'the link shows the view on the same page, with Back to the CA, the verdict in words and no nameless button' {
        $p = $script:W.FromLink
        $p.Sub | Should -Be 'Retire'
        $p.State | Should -BeIn @('NotReady', 'NotKnown', 'ReadyExcept', 'NothingFound')
        $p.CanGoBack | Should -BeTrue
        $p.BackText | Should -Match '^Back to '
        $p.Sections | Should -Match 'What could not be checked'
        $script:W.TitleRead | Should -Be $p.Title
        $script:W.TitleRead | Should -Match '^Can .+ be retired\?$'
        $script:W.VerdictOnScreen | Should -BeTrue
        $script:W.NamelessButtons | Should -Be 0
        $script:W.LinksInModel | Should -BeGreaterThan 1
        $script:W.LinksOnScreen | Should -Be $script:W.LinksInModel
        $script:W.BackToCa.Sub | Should -Be 'CA'
    }
    It 'Copy puts the whole view on the clipboard as text' {
        $script:W.Clipboard | Should -Be $script:W.CopyModel
        $script:W.Clipboard | Should -Match 'Verdict: '
    }
    It 'Explain mode marks PKI terms inside the view' {
        $script:W.ExplainInPane | Should -BeGreaterThan 0
    }
    It 'a template of the view opens in the same pane and Back returns to the view' {
        $script:W.TemplatePane | Should -Not -BeNullOrEmpty
        $script:W.TemplatePane.Sub | Should -Be 'Template'
        $script:W.BackFromTemplate.Sub | Should -Be 'Retire'
    }
    It 'a list of more than ten links is shown in full (it showed none: the staged list never reached the screen)' {
        $script:W.ManyLinks | Should -Be 14
    }
    It 'the palette entry of each CA opens the view of that CA, in the hierarchy, with Back to the CA' {
        @($script:W.PaletteStates).Count | Should -Be $script:W.CaCount
        foreach ($s in $script:W.PaletteStates) { $s | Should -Match '^(.+)=Retire/(NotReady|NotKnown|ReadyExcept|NothingFound)/Back to \1$' }
        $script:W.PaletteMode | Should -Be 'Hierarchy'
    }
    It '"Show them in Issued certificates" shows the table with this CA''s certificates only' {
        $script:W.IssuedMode | Should -Be 'Issued'
        $script:W.IssuedCa | Should -Be $script:W.IssuedWanted
        $script:W.IssuedRows | Should -BeGreaterThan 0
        $script:W.IssuedOther | Should -Be 0
    }
    It 'a results file without the readiness gives no verdict and says what to do' {
        $script:W.Older.State | Should -Be 'NotInResult'
        $script:W.Older.Pills | Should -Be 'Not worked out'
    }
    It 'showing the view (the model, the layout) never holds the window''s thread for more than 50 ms (median of five after a warm-up, per CA and step)' -Tag 'Perf' {
        ('readiness pane, median per step: {0}' -f ((@($script:W.Medians | ForEach-Object { '{0} {1:N1} ms' -f $_.Step, [double]$_.Ms })) -join '; ')) | Write-Host
        [int]$script:W.RowCount | Should -BeGreaterOrEqual 2
        @($script:W.Medians).Count | Should -Be (2 * [int]$script:W.RowCount)
        foreach ($x in @($script:W.Medians)) { [double]$x.Ms | Should -BeLessThan (Get-TestPerfBudget 50) -Because $x.Step }
    }
}