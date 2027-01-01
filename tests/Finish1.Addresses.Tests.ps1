# FINISH-1 Part C: the "Addresses" view of the "CAs and templates" page (docs/GUI-DESIGN.md section 14, parity PW-3 and PW-4): one row
# per address the run found (AIA, CDP, delta CRL, OCSP, CES, CEP, NDES), where it was found, whether the run contacted it and what each
# layer of the check said. Pure model first (every state, the filters, the pane), then the real window. Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiSummary.ps1', 'GuiPalette.ps1', 'GuiPki.ps1') { . (Join-Path $script:GuiFolder $f) }
    $script:ARow = {
        param([string]$Kind, [string]$KindText, [string]$Url, [bool]$Contacted, [string]$Result, [hashtable]$Layer = @{}, [string[]]$Ids = @(), [string]$Code = '')
        [pscustomobject]@{ Kind = $Kind; KindText = $KindText; Url = $Url; Host = ([uri]$Url).Host; Scope = 'Local'; FoundIn = 'URLs the CA Example Issuing CA 01 writes into issued certificates'; RelatedCAs = 'Example Issuing CA 01'
            Contacted = $Contacted; Dns = [string]$Layer.Dns; Tcp = [string]$Layer.Tcp; Tls = [string]$Layer.Tls; Http = [string]$Layer.Http; Content = [string]$Layer.Content; Result = $Result; StatusCode = $Code; FindingIds = [string[]]$Ids }
    }
    $script:Inv = [pscustomobject]@{ EndpointTable = [pscustomobject]@{ Rows = @(
                (& $script:ARow 'CDP' 'CRL (CDP)' 'http://pki.example.test/crl/issuing01.crl' $true 'Pass' @{ Dns = 'Pass'; Tcp = 'Pass'; Http = 'Pass'; Content = 'Pass' } @('F-1') 'OK'),
                (& $script:ARow 'AIA' 'CA certificate (AIA)' 'http://old.pki.example.test/aia/issuing01.crt' $true 'Fail' @{ Dns = 'Fail' } @('F-2') 'DNS_FAIL'),
                (& $script:ARow 'OCSP' 'OCSP responder' 'http://ocsp.pki.example.test/ocsp' $true 'Warning' @{ Dns = 'Pass'; Tcp = 'Pass'; Http = 'Warning' } @('F-3', 'F-4') 'OCSP_WARN'),
                (& $script:ARow 'CES' 'Enrollment web service (CES)' 'https://enroll.pki.example.test/ces/service.svc' $false 'Not checked')
            ); Counts = [pscustomobject]@{ Addresses = 4; Contacted = 3; NotContacted = 1; Failing = 1 } } }
    $script:V = Get-MspkiGuiAddressView -Inventory $script:Inv
    $script:Count = { param([string]$Filter) (New-Object System.Data.DataView($script:V.Table, $Filter, '', [System.Data.DataViewRowState]::CurrentRows)).Count }
}

Describe 'Addresses: the view model (pure), every state' {
    It 'populated: one row per address, the worst first, with plain words for the result and for every layer' {
        $script:V.State | Should -Be 'Populated'
        $script:V.Table.Rows.Count | Should -Be 4
        (@($script:V.View | ForEach-Object { [string]$_['ResultText'] }) -join ' | ') | Should -Be 'Failing | Warning | Pass | Not contacted'
        $fail = $script:V.View[0]
        [string]$fail['Url'] | Should -Be 'http://old.pki.example.test/aia/issuing01.crt'
        [string]$fail['DnsText'] | Should -Be 'Failed'
        [string]$fail['TcpText'] | Should -Be ([string][char]0x2014)
        [string]$script:V.View[2]['HttpText'] | Should -Be 'OK'
        # A row is read as its address, its kind and its result; the result is a word, never a colour alone.
        [string]$fail['Say'] | Should -Be 'http://old.pki.example.test/aia/issuing01.crt, CA certificate (AIA), Failing'
        [string]$script:V.View[3]['Say'] | Should -Match 'Not contacted$'
    }
    It 'the summary counts what is on the page, and the filter lists hold only what exists' {
        $script:V.Counts.Addresses | Should -Be 4; $script:V.Counts.NotContacted | Should -Be 1; $script:V.Counts.Failing | Should -Be 1
        $script:V.Summary | Should -Match '^4 addresses'
        $script:V.Summary | Should -Match '1 failing'
        $script:V.Summary | Should -Match '1 not contacted'
        ($script:V.Kinds -join ' | ') | Should -Be 'All | CA certificate (AIA) | CRL (CDP) | Enrollment web service (CES) | OCSP responder'
        ($script:V.Results -join ' | ') | Should -Be 'All | Failing | Warning | Pass | Not contacted'
    }
    It 'older result: no address table gives a designed empty state that says why and what to do' {
        $v = Get-MspkiGuiAddressView -Inventory ([pscustomobject]@{ EnterpriseCAs = @() })
        $v.State | Should -Be 'NotInResult'
        $v.Table.Rows.Count | Should -Be 0
        $v.EmptyTitle | Should -Be 'This results file has no address table'
        $v.EmptyText | Should -Match 'Run the health check again'
    }
    It 'empty: a run that found no address says so' {
        $v = Get-MspkiGuiAddressView -Inventory ([pscustomobject]@{ EndpointTable = [pscustomobject]@{ Rows = @(); Counts = [pscustomobject]@{ Addresses = 0 } } })
        $v.State | Should -Be 'Empty'
        $v.EmptyTitle | Should -Be 'This run found no address'
    }
}

Describe 'Addresses: the filters (a native row filter, no script per row)' {
    It 'no filter is an empty filter' { Get-MspkiGuiAddressFilter | Should -Be '' }
    It 'search words must all match (address, kind, where found, CA, status code)' {
        & $script:Count (Get-MspkiGuiAddressFilter -Text 'ocsp') | Should -Be 1
        & $script:Count (Get-MspkiGuiAddressFilter -Text 'example.test crl') | Should -Be 1
        & $script:Count (Get-MspkiGuiAddressFilter -Text 'dns_fail') | Should -Be 1
        & $script:Count (Get-MspkiGuiAddressFilter -Text 'issuing ca 01') | Should -Be 4
        & $script:Count (Get-MspkiGuiAddressFilter -Text 'zz-none') | Should -Be 0
    }
    It 'text is never filter syntax' {
        { & $script:Count (Get-MspkiGuiAddressFilter -Text "a' OR 1=1 [x] % *") } | Should -Not -Throw
        & $script:Count (Get-MspkiGuiAddressFilter -Text "' OR 'a'='a") | Should -Be 0
    }
    It 'by kind, by result, and "not contacted"' {
        & $script:Count (Get-MspkiGuiAddressFilter -Kind 'OCSP responder') | Should -Be 1
        & $script:Count (Get-MspkiGuiAddressFilter -Kind 'All') | Should -Be 4
        & $script:Count (Get-MspkiGuiAddressFilter -Result 'Failing') | Should -Be 1
        & $script:Count (Get-MspkiGuiAddressFilter -NotContacted $true) | Should -Be 1
        & $script:Count (Get-MspkiGuiAddressFilter -Kind 'CRL (CDP)' -Result 'Failing') | Should -Be 0
    }
}

Describe 'Addresses: the columns that fit (pure)' {
    It 'a narrow table shows Address, Kind and Result; the five layers come together; "Found in" needs the most room' {
        $n = Get-MspkiGuiAddressColumnPlan -Width 620
        $n.Layers | Should -BeFalse; $n.Found | Should -BeFalse; $n.Url | Should -BeTrue; $n.Kind | Should -BeTrue; $n.Result | Should -BeTrue
        $m = Get-MspkiGuiAddressColumnPlan -Width 960
        $m.Layers | Should -BeTrue; $m.Found | Should -BeFalse
        $w = Get-MspkiGuiAddressColumnPlan -Width 1300
        $w.Layers | Should -BeTrue; $w.Found | Should -BeTrue
        (Get-MspkiGuiAddressColumnPlan -Width 500).KindWidth | Should -BeLessThan 168
    }
}

Describe 'Addresses: the details pane of one address (pure)' {
    It 'names the address, where it was found, what each layer saw, and links to its findings' {
        $rows = @{ 'F-3' = [pscustomobject]@{ Finding = [pscustomobject]@{ Id = 'F-3'; Status = 'Warning'; StatusCode = 'OCSP_WARN'; Message = 'The responder answered late.' } } }
        $p = Get-MspkiGuiAddressPane -Row $script:V.View[1] -RowById $rows
        $p.Kind | Should -Be 'Pki'; $p.Sub | Should -Be 'Address'; $p.Key | Should -Be 'addr:http://ocsp.pki.example.test/ocsp'
        $p.Title | Should -Be 'ocsp.pki.example.test'
        $p.SubTitle | Should -Be 'http://ocsp.pki.example.test/ocsp'
        $p.TypeText | Should -Be 'OCSP responder'
        $p.Pills[0].Text | Should -Be 'Warning'
        ($p.Sections | ForEach-Object { $_.Title }) -join ' | ' | Should -Be 'Where the run found it | What the run saw | Findings on this address (2)'
        (@($p.Sections[1].Facts | ForEach-Object { '{0}={1}' -f $_.Name, $_.Value }) -join ' | ') | Should -Be 'Contacted=Yes | Name (DNS)=OK | Connection (TCP)=OK | Web answer (HTTP)=Warning | Result=Warning | Status code=OCSP_WARN'   # GUI-7 W-33: the code has its own row
        # A finding of this results file opens; one that is not in it is listed by its id and cannot be opened.
        $p.Sections[2].Findings.Count | Should -Be 2
        $p.Sections[2].Findings[0].CanOpen | Should -BeTrue
        $p.Sections[2].Findings[1].CanOpen | Should -BeFalse
        # Copy starts with the address itself ("Copy address").
        ($p.CopyText -split "`r`n")[0] | Should -Be 'http://ocsp.pki.example.test/ocsp'
        $p.HasEntity | Should -BeFalse; $p.HasMap | Should -BeFalse; $p.HasRetire | Should -BeFalse
    }
    It 'an address the run did not contact says so in words and shows no layer' {
        $p = Get-MspkiGuiAddressPane -Row $script:V.View[3]
        $p.Pills[0].Text | Should -Be 'Not contacted'
        $p.Note | Should -Match 'did not contact this address'
        (@($p.Sections[1].Facts | ForEach-Object { $_.Name }) -join ' | ') | Should -Be 'Contacted'
        $p.Sections[1].Facts[0].Value | Should -Be 'No'
    }
    It 'the page has palette entries for the view and its two quick filters' {
        $items = @(Get-MspkiGuiAddressPaletteItem -View $script:V)
        (@($items | ForEach-Object { $_.Action }) -join ' | ') | Should -Be 'pki:a:all | pki:a:failing | pki:a:notcontacted'
        $items[0].Title | Should -Be 'Addresses: all 4'
        (Get-MspkiGuiAddressPaletteItem -View (Get-MspkiGuiAddressView -Inventory $null)).Count | Should -Be 0
    }
}
Describe 'Addresses: the real window (view, filters, pane, copy, CSV, palette, keyboard, the 50 ms rule)' {
    BeforeAll {
        . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
        $folder = Join-Path $TestDrive 'out\estate'
        [void][System.IO.Directory]::CreateDirectory($folder)
        $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
        $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 40
        $script:Table = $doc.Inventory.EndpointTable
        $run = Join-Path $folder 'results.json'
        [System.IO.File]::WriteAllText($run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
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
                $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $run
                $g = $script:MspkiGui; $ui = $g.Ui
                $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
                $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
                & $settle
                # The clipboard is shared with the desktop: another program may hold it for a moment, so reading is tried a few times.
                $clip = { $t = ''; foreach ($try in 1..20) { try { $t = [string][System.Windows.Clipboard]::GetText(); break } catch { $t = 'CLIPBOARD: ' + $_.Exception.Message; Start-Sleep -Milliseconds 100 } }; $t }
                $r = [ordered]@{}
                $state = { [pscustomobject]@{ Mode = (Get-MspkiGuiPkiMode); Rows = [int]$ui.PkiAddrGrid.Items.Count; Showing = [string]$ui.TxtPkiAddrShowing.Text; Empty = ([string]$ui.PkiAddrEmpty.Visibility -eq 'Visible'); EmptyTitle = [string]$ui.TxtPkiAddrEmptyTitle.Text; ClearShown = ([string]$ui.BtnPkiAddrEmptyClear.Visibility -eq 'Visible'); Filters = ([string]$ui.PkiAddrFilters.Visibility -eq 'Visible'); CopyOn = [bool]$ui.BtnPkiAddrCopy.IsEnabled } }
                Select-MspkiGuiTab -Index 9; & $settle
                $r.PaletteHas = @($g.PaletteItems | Where-Object { [string]$_.Action -like 'pki:a:*' } | ForEach-Object { [string]$_.Action })
                # 1. The view, from its segment.
                $ui.RbPkiAddr.IsChecked = $true; & $settle
                $r.Open = & $state
                $r.Summary = [string]$ui.TxtPkiAddrSummary.Text
                $r.PanelVisible = [bool]$ui.PkiAddrPanel.IsVisible
                $r.OtherPanels = (@('PkiHierPanel', 'PkiTplPanel', 'PkiIssuedPanel') | Where-Object { $ui[$_].IsVisible }).Count
                $r.PaneBefore = [string]$ui.PkiHost.Content.Kind
                $r.FirstResult = [string]$ui.PkiAddrGrid.Items[0]['ResultText']
                $r.Total = [int]$g.Pki.Addresses.Counts.Addresses
                $r.NotContacted = [int]$g.Pki.Addresses.Counts.NotContacted
                $r.Failing = [int]$g.Pki.Addresses.Counts.Failing
                # 2. A row and its pane; what a screen reader is given for the row.
                $ui.PkiAddrGrid.SelectedIndex = 0; & $settle
                $c = $ui.PkiHost.Content
                $r.Pane = [pscustomobject]@{ Sub = [string]$c.Sub; Key = [string]$c.Key; SubTitle = [string]$c.SubTitle; Pill = [string]$c.Pills[0].Text; Sections = (@($c.Sections | ForEach-Object { $_.Title }) -join ' | ') }
                $r.RowUrl = [string]$ui.PkiAddrGrid.Items[0]['Url']
                $ui.PkiAddrGrid.UpdateLayout()
                $cont = $ui.PkiAddrGrid.ItemContainerGenerator.ContainerFromIndex(0)
                $r.RowName = $(if ($null -ne $cont) { [System.Windows.Automation.AutomationProperties]::GetName($cont) } else { '' })
                $r.RowSay = [string]$ui.PkiAddrGrid.Items[0]['Say']
                # 3. Copy: one row is the address; several rows are a table.
                try { [System.Windows.Clipboard]::Clear() } catch { $null = $_ }
                & $script:MspkiGuiPkiCopyAddr; & $settle
                $r.ClipOne = (& $clip)
                $ui.PkiAddrGrid.SelectAll(); & $script:MspkiGuiPkiCopyAddr; & $settle
                $r.ClipAll = (& $clip)
                $ui.PkiAddrGrid.UnselectAll(); $ui.PkiAddrGrid.SelectedIndex = 0; & $settle
                # 4. Filters: a word, nothing, a kind, "not contacted"; each timed with the layout that follows.
                $times = New-Object System.Collections.ArrayList
                $timed = { param([scriptblock]$do) $sw = [Diagnostics.Stopwatch]::StartNew(); & $do; $win.UpdateLayout(); [void]$times.Add([double]$sw.Elapsed.TotalMilliseconds); Wait-MspkiGuiIdle -Rounds 1 }
                $word = ([uri]$r.RowUrl).Host
                & $timed { $ui.FltPkiAddr.Text = $word }; & $settle
                $r.Search = & $state
                $r.SearchOther = @($ui.PkiAddrGrid.Items | Where-Object { -not ([string]$_['Search']).Contains($word.ToLowerInvariant()) }).Count
                & $timed { $ui.FltPkiAddr.Text = 'zz-no-such-address' }; & $settle
                $r.NoMatch = & $state
                & $timed { Clear-MspkiGuiPkiAddressFilter }; & $settle
                $r.Cleared = & $state
                & $timed { $ui.FltPkiAddrKind.SelectedIndex = 1 }; & $settle
                $r.Kind = & $state
                $r.KindWanted = [string]$ui.FltPkiAddrKind.SelectedItem
                $r.KindOther = @($ui.PkiAddrGrid.Items | Where-Object { [string]$_['KindText'] -ne [string]$ui.FltPkiAddrKind.SelectedItem }).Count
                & $timed { Clear-MspkiGuiPkiAddressFilter }
                # A row is selected and its pane is on show; the chip then takes that row out of the table.
                $ui.PkiAddrGrid.SelectedIndex = 0; & $settle
                $r.NotBeforeKey = [string]$ui.PkiHost.Content.Key
                $r.NotBeforeContacted = [bool]$ui.PkiAddrGrid.SelectedItem['Contacted']
                & $timed { $ui.ChipPkiAddrNot.IsChecked = $true }; & $settle
                $r.Not = & $state
                $r.NotSelected = ($null -ne $ui.PkiAddrGrid.SelectedItem)
                $r.NotPaneKey = $(if ($null -ne $ui.PkiHost.Content -and $null -ne $ui.PkiHost.Content.PSObject.Properties['Key']) { [string]$ui.PkiHost.Content.Key } else { '' })
                & $timed { Clear-MspkiGuiPkiAddressFilter }; & $settle
                $r.Times = $times.ToArray()
                # The 50 ms rule (FIX-12, prompt item 9): every action is timed in pairs that change the state each time (A, then B back), one
                # warm-up pair first and not counted, then five; the median of the five is held to the rule (a single sample on a shared desktop
                # failed the same way before GUI-7). Each sample includes the layout that follows.
                $medians = [ordered]@{}
                $pair = {
                    param([string]$NameA, [scriptblock]$A, [string]$NameB, [scriptblock]$B)
                    $sa = New-Object System.Collections.ArrayList; $sb = New-Object System.Collections.ArrayList
                    . (Join-Path $folder '..\..\tests\TestTiming.ps1')
                    foreach ($i in 0..5) {
                        Clear-TestTimingMemory; $sw = [Diagnostics.Stopwatch]::StartNew(); & $A $i; $win.UpdateLayout(); $ms = [double]$sw.Elapsed.TotalMilliseconds; if ($i -gt 0) { [void]$sa.Add($ms) }; Wait-MspkiGuiIdle -Rounds 1
                        Clear-TestTimingMemory; $sw = [Diagnostics.Stopwatch]::StartNew(); & $B $i; $win.UpdateLayout(); $ms = [double]$sw.Elapsed.TotalMilliseconds; if ($i -gt 0) { [void]$sb.Add($ms) }; Wait-MspkiGuiIdle -Rounds 1
                    }
                    $medians[$NameA] = @($sa | Sort-Object)[2]; $medians[$NameB] = @($sb | Sort-Object)[2]
                }
                & $pair 'type a word in the search' { param($i) $ui.FltPkiAddr.Text = ('pki', 'crl', 'ocsp', 'example', 'http', 'pki')[$i] } 'empty the search' { param($i) $ui.FltPkiAddr.Text = '' }
                & $pair 'choose a kind' { param($i) $ui.FltPkiAddrKind.SelectedIndex = 1 } 'clear the filters (after a kind)' { param($i) Clear-MspkiGuiPkiAddressFilter }
                & $pair 'tick "not contacted"' { param($i) $ui.ChipPkiAddrNot.IsChecked = $true } 'clear the filters (after the chip)' { param($i) Clear-MspkiGuiPkiAddressFilter }
                $nRows = [Math]::Max(1, $ui.PkiAddrGrid.Items.Count)
                & $pair 'open a row' { param($i) $ui.PkiAddrGrid.SelectedIndex = ((2 * $i) % $nRows); Show-MspkiGuiPkiPane -Tag ('addr:' + [string]$ui.PkiAddrGrid.SelectedItem['Url']) } 'open another row' { param($i) $ui.PkiAddrGrid.SelectedIndex = ((2 * $i + 1) % $nRows); Show-MspkiGuiPkiPane -Tag ('addr:' + [string]$ui.PkiAddrGrid.SelectedItem['Url']) }
                & $pair 'switch to the hierarchy' { param($i) Set-MspkiGuiPkiView -Mode Hierarchy } 'switch back to the addresses' { param($i) Set-MspkiGuiPkiView -Mode Addresses }
                $r.Medians = [pscustomobject]$medians
                # 5. Export CSV: into the run's own folder, the rows on show.
                $r.Export = [string](Export-MspkiGuiPkiView -Grid Addresses); & $settle
                # 6. Keyboard: Ctrl+F lands in the view's search; the palette entries open the view with their filter.
                [void]$ui.PkiAddrGrid.Focus(); Invoke-MspkiGuiShortcut -Key 'F' -Ctrl $true | Out-Null; & $settle
                $r.CtrlF = [object]::ReferenceEquals([System.Windows.Input.Keyboard]::FocusedElement, $ui.FltPkiAddr)
                Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
                Invoke-MspkiGuiPaletteAction -Action 'pki:a:notcontacted'; & $settle
                $r.PalNot = & $state
                Invoke-MspkiGuiPaletteAction -Action 'pki:a:failing'; & $settle
                $r.PalFail = & $state
                $r.PalFailResult = [string]$ui.FltPkiAddrResult.SelectedItem
                Invoke-MspkiGuiPaletteAction -Action 'pki:a:all'; & $settle
                $r.PalAll = & $state
                # 7. Explain mode marks PKI terms in the view.
                Set-MspkiGuiExplainMode -On $true; & $settle
                $r.Explain = [int]$g.ExplainCount
                Set-MspkiGuiExplainMode -On $false; & $settle
                # 8. The minimum size: the fourth segment is inside the window and the table keeps rows on show.
                $min = Get-MspkiGuiSnapshotMinimumSize -Window $win
                Set-MspkiGuiSnapshotLayout -Window $win -Width $min.Width -Height $min.Height; & $settle
                $pt = $ui.RbPkiAddr.TransformToAncestor($win).Transform((New-Object System.Windows.Point(0, 0)))
                $r.MinSegmentRight = [double]($pt.X + $ui.RbPkiAddr.ActualWidth); $r.MinWidth = [double]$min.Width
                $r.MinGridHeight = [double]$ui.PkiAddrGrid.ActualHeight
                # No horizontal scroll bar at the minimum size: the columns on show fit the table.
                $ui.PkiAddrGrid.UpdateLayout()
                $r.MinColumnsWidth = [double](@($ui.PkiAddrGrid.Columns | Where-Object { $_.Visibility -eq 'Visible' } | ForEach-Object { $_.ActualWidth }) | Measure-Object -Sum).Sum
                $r.MinGridWidth = [double]$ui.PkiAddrGrid.ActualWidth
                $r.MinColumns = (@($ui.PkiAddrGrid.Columns | Where-Object { $_.Visibility -eq 'Visible' } | ForEach-Object { [string]$_.Header }) -join ',')
                $r.MinFilterBottomOk = ($ui.PkiAddrFilters.ActualHeight -lt 120)
                Clear-MspkiGuiSnapshotLayout -Window $win; & $settle
                # 9. An older results file: no table.
                $g.Pki.Addresses = Get-MspkiGuiAddressView -Inventory ([pscustomobject]@{ EnterpriseCAs = @() })
                Set-MspkiGuiPkiAddressData -View $g.Pki.Addresses; & $settle
                $r.Older = & $state
                $win.Close()
                [pscustomobject]$r
            }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument($script:OutRoot).AddArgument($run)
        try {
            $out = @((Invoke-TestStaWindow -PowerShell $ps))
            if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
        }
        finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
        $script:W = @($out | Where-Object { $_ -isnot [string] })[-1]
        $script:Msg = @($out | Where-Object { $_ -is [string] })
        foreach ($k in 'Open', 'Search', 'NoMatch', 'Kind', 'Not', 'PalFail', 'Older') { '{0}: {1}' -f $k, (($script:W.$k | Format-List | Out-String -Width 300).Trim() -replace '\s*\r?\n\s*', '; ') | Write-Host }
        $t = @($script:W.Times | Sort-Object)
        ('addresses view: {0} samples, median {1:N0} ms, worst {2:N0} ms; summary: {3}' -f $t.Count, $t[[int][math]::Floor($t.Count / 2)], $t[-1], $script:W.Summary) | Write-Host
        # Which steps were the slowest (GUI-7): 0-6 the first filters, 7-26 twenty searches, 27-36 ten rows opened, 37-46 ten view switches.
        $n = 0; $byStep = @($script:W.Times | ForEach-Object { [pscustomobject]@{ Step = $n; Ms = [double]$_ }; $n++ })
        ('addresses view, slowest steps: {0}' -f ((@($byStep | Sort-Object Ms -Descending | Select-Object -First 5 | ForEach-Object { '#{0} {1:N1} ms' -f $_.Step, $_.Ms })) -join ', ')) | Write-Host
    }
    It 'the sample holds the address table and no Windows message box opened' {
        $script:Msg.Count | Should -Be 0
        @($script:Table.Rows).Count | Should -BeGreaterThan 5
    }
    It 'the fourth view shows every address, the worst first, and only its own panel' {
        $script:W.PanelVisible | Should -BeTrue
        $script:W.OtherPanels | Should -Be 0
        $script:W.Open.Mode | Should -Be 'Addresses'
        $script:W.Open.Rows | Should -Be @($script:Table.Rows).Count
        $script:W.Open.Showing | Should -Be ('Showing all {0} addresses' -f @($script:Table.Rows).Count)
        $script:W.Open.Empty | Should -BeFalse
        $script:W.Summary | Should -Match ('^{0} addresses' -f @($script:Table.Rows).Count)
        if ($script:W.Failing -gt 0) { $script:W.FirstResult | Should -BeIn @('Failing', 'Check failed', 'Critical') }
    }
    It 'a row opens its pane, and the row is named for a screen reader by address, kind and result' {
        $script:W.Pane.Sub | Should -Be 'Address'
        $script:W.Pane.Key | Should -Be ('addr:' + $script:W.RowUrl)
        $script:W.Pane.SubTitle | Should -Be $script:W.RowUrl
        $script:W.Pane.Sections | Should -Match '^Where the run found it \| What the run saw'
        $script:W.RowName | Should -Be $script:W.RowSay
        $script:W.RowName | Should -Match ([regex]::Escape($script:W.RowUrl))
    }
    It 'Copy: one row is the address alone, several rows are a table with a header' {
        $script:W.ClipOne | Should -Be $script:W.RowUrl
        $lines = @($script:W.ClipAll -split "`r`n")
        $lines.Count | Should -Be ($script:W.Total + 1)
        $lines[0] | Should -Match '^Address\tKind\tResult\tContacted\tDNS'
    }
    It 'search, kind and "not contacted" hold what they say; nothing found is a designed state with Clear' {
        $script:W.Search.Rows | Should -BeGreaterThan 0
        $script:W.Search.Rows | Should -BeLessOrEqual $script:W.Total
        $script:W.SearchOther | Should -Be 0
        $script:W.Search.Showing | Should -Match '^Showing (all )?\d+'
        $script:W.NoMatch.Rows | Should -Be 0
        $script:W.NoMatch.Empty | Should -BeTrue
        $script:W.NoMatch.EmptyTitle | Should -Be 'No address matches'
        $script:W.NoMatch.ClearShown | Should -BeTrue
        $script:W.NoMatch.CopyOn | Should -BeFalse
        $script:W.Cleared.Rows | Should -Be $script:W.Total
        $script:W.Kind.Rows | Should -BeGreaterThan 0
        $script:W.KindOther | Should -Be 0
        $script:W.Not.Rows | Should -Be $script:W.NotContacted
    }
    It 'the details pane never shows an address that the filters took out of the table' {
        $script:W.NotBeforeKey | Should -BeLike 'addr:*'
        $script:W.NotBeforeContacted | Should -BeTrue
        $script:W.NotSelected | Should -BeFalse
        $script:W.NotPaneKey | Should -Not -BeLike 'addr:*'
    }
    It 'Export CSV writes the rows on show into the output folder, with a header' {
        $script:W.Export | Should -Not -BeNullOrEmpty
        ([System.IO.Path]::GetFullPath($script:W.Export)).StartsWith([System.IO.Path]::GetFullPath($script:OutRoot), [StringComparison]::OrdinalIgnoreCase) | Should -BeTrue
        $csv = @([System.IO.File]::ReadAllLines($script:W.Export))
        $csv[0] | Should -Match 'Address'
        $csv[0] | Should -Match 'Found in'
        $csv.Count | Should -Be ($script:W.Total + 1)
    }
    It 'keyboard: Ctrl+F lands in the search; the palette has the view and opens it with its filter' {
        $script:W.CtrlF | Should -BeTrue
        $script:W.PaletteHas | Should -Contain 'pki:a:all'
        $script:W.PalNot.Mode | Should -Be 'Addresses'
        $script:W.PalNot.Rows | Should -Be $script:W.NotContacted
        $script:W.PalAll.Rows | Should -Be $script:W.Total
        if ($script:W.Failing -gt 0) { $script:W.PalFailResult | Should -Be 'Failing'; $script:W.PalFail.Rows | Should -BeGreaterThan 0 }
    }
    It 'Explain mode marks PKI terms of the view' {
        $script:W.Explain | Should -BeGreaterThan 0
    }
    It 'at the minimum size the fourth segment is inside the window and the table keeps room' {
        $script:W.MinSegmentRight | Should -BeLessOrEqual $script:W.MinWidth
        $script:W.MinGridHeight | Should -BeGreaterThan 150
        $script:W.MinColumns | Should -Be 'Address,Kind,Result'
        $script:W.MinColumnsWidth | Should -BeLessOrEqual $script:W.MinGridWidth
    }
    It 'an older results file shows a designed empty state and hides the filters' {
        $script:W.Older.Empty | Should -BeTrue
        $script:W.Older.EmptyTitle | Should -Be 'This results file has no address table'
        $script:W.Older.Filters | Should -BeFalse
        $script:W.Older.ClearShown | Should -BeFalse
    }
    It 'filtering, opening a row and switching the view never hold the window''s thread for more than 50 ms (median of five after a warm-up, per action)' -Tag 'Perf' {
        $m = @($script:W.Medians.PSObject.Properties)
        ('addresses view, median per action: {0}' -f ((@($m | ForEach-Object { '{0} {1:N1} ms' -f $_.Name, [double]$_.Value })) -join '; ')) | Write-Host
        $m.Count | Should -Be 10
        foreach ($x in $m) { [double]$x.Value | Should -BeLessThan (Get-TestPerfBudget 50) -Because $x.Name }
    }
}