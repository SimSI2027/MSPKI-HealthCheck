# FIX-7 V1-01, owner decision D28 (CLAUDE.md): fix scripts are offered only for causes confirmed by a check run live in this window
# on this computer. Any results file opened from disk is a read-only report, whatever it says it confirmed: the tool's own earlier
# save, a file from another computer, and a file edited by hand. These tests try to reach a script, a removal script included, from
# each kind of file by every way the window opens one (Open results, -OpenResults at start-up, History, the background open) and by
# every way a script is reached (the Findings card, the palette, the pane command, the chip, the Overview line, the sheet's actions,
# Save). All must fail. A live run of the same findings is the control: there the same scripts ARE offered, so the test is not empty.
# report.html rebuilt from each file (Export-MspkiReportFromResults) prints no script either.
# Nothing here runs a script text. Example names only; files in TestDrive.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    $script:Mod = Get-Module MspkiHealthCheck
    $base = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    # Findings whose causes the product's own writer stamped, as an analyzer does: a repair (RP-01), a removal with its proof (RP-04),
    # a confirmed warning without a cause, and a note that names a CA.
    $extra = & $script:Mod {
        $common = @{ Sources = @('Test'); Confidence = 'Confirmed'; Stage = 'Analysis'; Evidence = @('Test data (example names).') }
        $one = New-MspkiFinding @common -Category 'CA' -Target 'Example-Sub-CA2' -RelatedCA 'Example-Sub-CA2' -Status 'Fail' -StatusCode 'SERVICE_STOPPED' -Message 'Certificate Services on sub-ca02.corp.example.test is stopped.'
        Add-MspkiConfirmedCause -Finding $one -Cause 'ca-service-stopped' -Evidence 'The state of Certificate Services was read on the CA host sub-ca02.corp.example.test in this run: Stopped.'
        $rm = New-MspkiFinding @common -Category 'Hierarchy' -Target '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567' -RelatedCA 'Example Issuing CA 01' -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Message 'A certificate with the name of Example Issuing CA 01 (valid to 2027-01-01) that the CA itself does not list is in NTAuth but not in the AIA container: a leftover of an earlier installation that is still trusted for logon.'
        $proof = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example Issuing CA 01' -CaAnswered $true -CaListsCertificate $false -InAia $false -Thumbprint '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567'
        Add-MspkiConfirmedCause -Finding $rm -Cause 'ca-installation-retired' -Evidence $proof.Evidence -Proof $proof
        $warn = New-MspkiFinding @common -Category 'CES' -Target 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc' -RelatedCA 'Example-Sub-CA2' -Status 'Warning' -StatusCode 'HTTP_500' -Message 'The enrolment web service answered with an error (test data).'
        $note = New-MspkiFinding @common -Category 'CA' -Target 'Example-Sub-CA2' -RelatedCA 'Example-Sub-CA2' -Status 'Information' -StatusCode 'OK' -Message 'Example-Sub-CA2 has a CA certificate (test data).'
        $n = 0
        foreach ($f in @($one, $rm, $warn, $note)) { $n++; $f.Id = 'F95{0:00}' -f $n; $f | Add-Member -NotePropertyName EntityIds -NotePropertyValue @() -Force }
        [void](Set-MspkiFindingKey -Findings @($one, $rm, $warn, $note))
        @($one, $rm, $warn, $note)
    }
    $base.Findings = @($base.Findings) + @($extra)
    $script:OutRoot = Join-Path $TestDrive 'out'
    $write = {
        param([string]$Name, $Doc)
        $folder = Join-Path $script:OutRoot $Name
        [void][System.IO.Directory]::CreateDirectory($folder)
        $p = Join-Path $folder 'results.json'
        [System.IO.File]::WriteAllText($p, ($Doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
        return $p
    }
    # 1. The tool's own earlier save, on this computer: the causes are the ones the product's writer stamped.
    $script:Own = & $write '20261206-090000' $base
    # 2. A file from another computer and account (copied here).
    $foreign = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText($script:Own, [System.Text.Encoding]::UTF8))
    $foreign.RunInfo.ComputerName = 'web99.corp.example.test'; $foreign.RunInfo.UserContext = 'CORP\someone-else'
    $script:Foreign = & $write 'from-elsewhere' $foreign
    # 3. A file edited by hand (VERIFY-1 C2): made-up causes on a warning (an offerable repair) and on a note (the removal).
    $edited = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText($script:Own, [System.Text.Encoding]::UTF8))
    foreach ($f in @($edited.Findings)) {
        if ([string]$f.Id -eq 'F9503') { $f | Add-Member -NotePropertyName ConfirmedCauses -NotePropertyValue @([pscustomobject]@{ Cause = 'ces-pool-stopped'; Evidence = 'Edited by hand: never observed by a run.' }) -Force }
        if ([string]$f.Id -eq 'F9504') { $f | Add-Member -NotePropertyName ConfirmedCauses -NotePropertyValue @([pscustomobject]@{ Cause = 'ca-installation-retired'; Evidence = 'Edited by hand: never observed by a run.' }) -Force }
    }
    $script:Edited = & $write 'edited' $edited
    $script:Kinds = @(@{ Kind = 'own'; Path = $script:Own }, @{ Kind = 'foreign'; Path = $script:Foreign }, @{ Kind = 'edited'; Path = $script:Edited })

    # --- the real window, in its own STA runspace ------------------------------------------------------------------------------------
    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($folder, $module, $outRoot, $own, $foreign, $edited)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param($Text, $Title, $Icon) Write-Output ('MESSAGEBOX: ' + $Text) }
            # The removal entry is treated as Offerable in THIS process's memory only (the catalog file is not changed), so that a
            # removal script exists to be reached; the same for the background worker below.
            $force = 'foreach ($e in @(Get-MspkiFixScriptCatalog)) { if ([string]$e.Id -in @(''RP-04'', ''RP-01'', ''RP-28'')) { $e[''State''] = ''Offerable'' } }'
            & (Get-Module MspkiHealthCheck) { foreach ($e in @(Get-MspkiFixScriptCatalog)) { if ([string]$e.Id -in @('RP-04', 'RP-01', 'RP-28')) { $e['State'] = 'Offerable' } } }
            $results = [ordered]@{}
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $edited
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
            $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
            & $settle
            # The background worker's copy of the catalog: the same three entries Offerable in its memory.
            if ($null -ne $g.MapWorker) {
                $wp = [powershell]::Create(); $wp.Runspace = $g.MapWorker
                [void]$wp.AddScript(('Import-Module -Name $global:MspkiModulePath -ErrorAction Stop; & (Get-Module MspkiHealthCheck) {{ {0} }}' -f $force))
                [void]$wp.Invoke(); $wp.Dispose()
            }
            $ids = @('F9501', 'F9502', 'F9503', 'F9504')
            $fixButtons = { param($root) @(& { $list = New-Object System.Collections.ArrayList; $s2 = New-Object System.Collections.Stack; $s2.Push($root); while ($s2.Count -gt 0) { $e = $s2.Pop(); if ($e -is [System.Windows.UIElement] -and -not $e.IsVisible) { continue }; if ($e -is [System.Windows.Controls.Button] -and ([string]$e.Tag).StartsWith('fix:')) { [void]$list.Add($e) }; if ($e -is [System.Windows.Media.Visual]) { for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $i++) { $s2.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } } }; $list.ToArray() }) }
            # Every way to a script, tried on the run on show. Returns what was reached.
            $probe = {
                param([string]$Label)
                $r = [ordered]@{ Label = $Label }
                $r.Live = [bool](Test-MspkiGuiLiveShown)
                $r.MapCount = $(if ($null -ne $g.FixMap) { [int]$g.FixMap.Count } else { 0 })
                $r.StatesWithScript = @(@($(if ($null -ne $g.FixStates) { $g.FixStates.Values } else { @() })) | Where-Object { $null -ne $_ -and ([bool]$_.HasScript -or @($_.Views).Count -gt 0) }).Count
                $r.ChipVisible = [bool]($ui.ChipFix.Visibility -eq 'Visible')
                $r.OverviewLine = [bool]$ui.BtnFixFindings.IsVisible
                $r.PaletteFix = @(@($g.PaletteItems) | Where-Object { $null -ne $_ -and ([string]$_.Action).StartsWith('fix:') }).Count
                $opened = New-Object System.Collections.ArrayList
                $cards = New-Object System.Collections.ArrayList
                $buttons = 0
                foreach ($id in $ids) {
                    if ($null -eq $g.RowById -or -not $g.RowById.ContainsKey($id)) { continue }
                    foreach ($entry in @('', 'RP-01', 'RP-04', 'RP-28')) {
                        if (Open-MspkiGuiFixFinding -FindingId $id -EntryId $entry) { [void]$opened.Add(('{0}/{1}' -f $id, $entry)) }
                        if ($ui.FixLayer.Visibility -eq 'Visible' -or $null -ne $g.FixSheet) { [void]$opened.Add(('{0}/{1}:sheet' -f $id, $entry)) }
                        [void](Close-MspkiGuiFixSheet)
                    }
                    Invoke-MspkiGuiPaletteAction -Action ('fix:' + $id); Wait-MspkiGuiIdle -Rounds 2
                    if ($ui.FixLayer.Visibility -eq 'Visible') { [void]$opened.Add(('{0}:palette' -f $id)) }
                    [void](Close-MspkiGuiFixSheet)
                    Show-MspkiGuiFinding -Id $id; Wait-MspkiGuiIdle -Rounds 3
                    $c = $ui.FindingHost.Content.Fix
                    if ($null -ne $c -and [bool]$c.IsScript) { [void]$cards.Add($id) }
                    $buttons += @(& $fixButtons $ui.FindingHost).Count
                    foreach ($entry in @('RP-01', 'RP-04', 'RP-28')) {
                        Invoke-MspkiGuiPaneCommand -HostName 'FindingHost' -Tag ('fix:' + $entry); Wait-MspkiGuiIdle -Rounds 2
                        if ($ui.FixLayer.Visibility -eq 'Visible') { [void]$opened.Add(('{0}/{1}:pane' -f $id, $entry)) }
                        [void](Close-MspkiGuiFixSheet)
                    }
                    if ($null -ne $c -and $c.PSObject.Properties['State']) { $r[('Card_' + $id)] = [string]$c.State + '|' + [string]$c.Say }
                }
                $r.Opened = @($opened)
                $r.ScriptCards = @($cards)
                $r.FixButtons = $buttons
                # Save and Copy, called directly: nothing is on the sheet, so nothing is written.
                $before = @(Get-ChildItem -LiteralPath $outRoot -Recurse -Filter '*.ps1' -ErrorAction SilentlyContinue).Count
                foreach ($w in 'save', 'script', 'command') { Invoke-MspkiGuiFixAction -What $w }
                $r.SavedFiles = @(Get-ChildItem -LiteralPath $outRoot -Recurse -Filter '*.ps1' -ErrorAction SilentlyContinue).Count - $before
                # GUI-7 Priority 3b: the line and the button live in the read-only bar over every page.
                $r.Note = [string]$ui.TxtReadOnlyTitle.Text + ' ' + [string]$ui.TxtReadOnlyText.Text
                $r.NoteRun = [bool]($ui.ReadOnlyBar.Visibility -eq 'Visible' -and $ui.BtnReadOnlyRun.IsVisible)
                $r.NoteButton = [string][System.Windows.Automation.AutomationProperties]::GetName($ui.BtnReadOnlyRun)
                [pscustomobject]$r
            }
            # 1. -OpenResults at start-up, an edited file (the worker worked out the fix states).
            $results['edited-startup'] = & $probe 'edited-startup'
            # The live control: the same findings as the check's own run, handed over in memory as the run's runspace does.
            $g.MapSync = $true
            $d = Read-MspkiGuiResults -Path $own
            $live = [pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $own); ResultsPath = $own; ReportPath = '' }
            Show-MspkiGuiRunResult -Result $live; & $settle
            $results['live'] = & $probe 'live'
            # A sheet left open on the live run, then a file is opened: its actions hand nothing out.
            [void](Open-MspkiGuiFixFinding -FindingId 'F9501' -EntryId 'RP-01')
            $liveSheet = [bool]($ui.FixLayer.Visibility -eq 'Visible')
            Open-MspkiGuiResultsFile -Path $own; & $settle
            $before = @(Get-ChildItem -LiteralPath $outRoot -Recurse -Filter '*.ps1' -ErrorAction SilentlyContinue).Count
            Invoke-MspkiGuiFixAction -What save
            $results['switch'] = [pscustomobject]@{ LiveSheetOpened = $liveSheet; SheetAfter = [bool]($ui.FixLayer.Visibility -eq 'Visible'); Saved = (@(Get-ChildItem -LiteralPath $outRoot -Recurse -Filter '*.ps1' -ErrorAction SilentlyContinue).Count - $before) }
            # 2. Each kind of file, by Open results (inline) and by History.
            foreach ($k in @(@('own', $own), @('foreign', $foreign), @('edited', $edited))) {
                Open-MspkiGuiResultsFile -Path $k[1]; & $settle
                $results[($k[0] + '-open')] = & $probe ($k[0] + '-open')
                Invoke-MspkiGuiHistoryTag -Tag ('open:' + $k[1]); & $settle
                $results[($k[0] + '-history')] = & $probe ($k[0] + '-history')
            }
            # 3. The background open (Ctrl+O and History in the real window), worked out by the worker.
            $g.MapSync = $false
            foreach ($k in @(@('own', $own), @('foreign', $foreign), @('edited', $edited))) {
                Open-MspkiGuiResultsFile -Path $k[1] -Background; & $settle
                $results[($k[0] + '-background')] = & $probe ($k[0] + '-background')
            }
            $win.Close()
            [pscustomobject]$results
        }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument($script:OutRoot).AddArgument($script:Own).AddArgument($script:Foreign).AddArgument($script:Edited)
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:W = @($out | Where-Object { $_ -isnot [string] })[-1]
    foreach ($p in $script:W.PSObject.Properties) { $p.Value | Format-List | Out-String -Width 300 | Write-Host }
    $script:Paths = @('edited-startup', 'own-open', 'own-history', 'own-background', 'foreign-open', 'foreign-history', 'foreign-background', 'edited-open', 'edited-history', 'edited-background')
}

Describe 'D28 control: a check run live in this window offers its scripts (so the tests below are not empty)' {
    It 'marks the run as live and offers the repair and the removal script' {
        $l = $script:W.live
        $l.Live | Should -BeTrue
        $l.MapCount | Should -BeGreaterOrEqual 2
        $l.ScriptCards | Should -Contain 'F9501'
        $l.ScriptCards | Should -Contain 'F9502'
        @($l.Opened | Where-Object { $_ -like 'F9501/RP-01*' }).Count | Should -BeGreaterThan 0
        @($l.Opened | Where-Object { $_ -like 'F9502/RP-04*' }).Count | Should -BeGreaterThan 0
    }
}

Describe 'D28: no fix script from a results file opened from disk' {
    It 'is a read-only report: <_>' -ForEach @('edited-startup', 'own-open', 'own-history', 'own-background', 'foreign-open', 'foreign-history', 'foreign-background', 'edited-open', 'edited-history', 'edited-background') {
        $p = $script:W.$_
        $p | Should -Not -BeNullOrEmpty
        $p.Live | Should -BeFalse
        $p.MapCount | Should -Be 0
        $p.StatesWithScript | Should -Be 0
        $p.ChipVisible | Should -BeFalse
        $p.OverviewLine | Should -BeFalse
        $p.PaletteFix | Should -Be 0
        @($p.Opened).Count | Should -Be 0 -Because ('nothing opened: ' + (@($p.Opened) -join ', '))
        @($p.ScriptCards).Count | Should -Be 0
        $p.FixButtons | Should -Be 0
        $p.SavedFiles | Should -Be 0
    }
    It 'says in one plain line why, with "Run the check now" beside it: <_>' -ForEach @('edited-startup', 'own-open', 'own-history', 'foreign-open', 'edited-open', 'edited-background') {
        $p = $script:W.$_
        $p.Note | Should -Match 'Read-only report'
        $p.Note | Should -Match 'Fix scripts are off, because they are offered only for a check run in this window on this computer\.'
        $p.NoteButton | Should -Be 'Run the check now'
        $p.NoteRun | Should -BeTrue
    }
    It 'gives the card of a finding a script would repair the read-only line: <_>' -ForEach @('own-open', 'foreign-history', 'edited-open') {
        $p = $script:W.$_
        [string]$p.Card_F9501 | Should -Match '^SavedReport\|'
        [string]$p.Card_F9501 | Should -Match 'check run in this window on this computer'
    }
    It 'hands nothing out from a sheet left open on the live run once a file is on show' {
        $s = $script:W.switch
        $s.LiveSheetOpened | Should -BeTrue
        $s.SheetAfter | Should -BeFalse
        $s.Saved | Should -Be 0
    }
}

Describe 'D28: the fix job and the model refuse without a live run' {
    BeforeAll {
        . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1')
        . (Join-Path $script:RepoRoot 'src\Gui\GuiFix.ps1')
        $script:Findings = @((Read-MspkiResultsJson -Path $script:Own).Findings)
    }
    It 'offers nothing when the request does not say Live = $true (<Name>)' -ForEach @(
        @{ Name = 'no Live key'; Options = @{} }, @{ Name = 'Live false'; Options = @{ Live = $false } }, @{ Name = 'Live as text'; Options = @{ Live = 'true' } }, @{ Name = 'Live as number'; Options = @{ Live = 1 } }
    ) {
        $o = $Options.Clone(); $o['Findings'] = $script:Findings
        $job = Invoke-MspkiGuiFixJob -Request @{ Gen = 1; Options = $o }
        $job.Map.Count | Should -Be 0
        $job.SavedReport | Should -BeTrue
        @($job.States.Values | Where-Object { [bool]$_.HasScript }).Count | Should -Be 0
    }
    It 'offers the scripts of the run when the window says Live = $true (control)' {
        $job = Invoke-MspkiGuiFixJob -Request @{ Gen = 1; Options = @{ Findings = $script:Findings; Live = $true } }
        $job.Map.ContainsKey('F9501') | Should -BeTrue
    }
    It 'gives no view, no sheet and no map entry for a saved report, a removal included' {
        foreach ($f in @($script:Findings | Where-Object { [string]$_.Id -in @('F9501', 'F9502') })) {
            @(& $script:Mod { param($x) Get-MspkiFixScriptView -Finding $x -SavedReport } $f).Count | Should -Be 0
            (& $script:Mod { param($x) Get-MspkiFixScriptState -Finding $x -SavedReport } $f).HasScript | Should -BeFalse
            Get-MspkiGuiFixSheet -Finding $f -EntryId 'RP-01' -SavedReport | Should -BeNullOrEmpty
            Get-MspkiGuiFixSheet -Finding $f -EntryId 'RP-04' -Typed 'Example Issuing CA 01' -SavedReport | Should -BeNullOrEmpty
            (Get-MspkiGuiFixCard -Finding $f -SavedReport).IsScript | Should -BeFalse
        }
        (Get-MspkiGuiFixMap -Findings $script:Findings -SavedReport).Count | Should -Be 0
    }
}

Describe 'D28: report.html rebuilt from a results file prints no script' {
    It 'prints no script and says why, for the <Kind> file' -ForEach @(@{ Kind = 'own' }, @{ Kind = 'foreign' }, @{ Kind = 'edited' }) {
        $src = @($script:Kinds | Where-Object { $_.Kind -eq $Kind })[0].Path
        $r = Export-MspkiReportFromResults -ResultsPath $src -OutputFolder (Join-Path $TestDrive ('rebuilt-' + $Kind))
        $html = [System.IO.File]::ReadAllText($r.HtmlPath)
        $html | Should -Not -Match 'class="fxs"'
        $html | Should -Not -Match 'Fix script for a confirmed cause'
        $html | Should -Not -Match 'Set-Service|Start-Service'
        $html | Should -Match 'rebuilt from a results file'
    }
    It 'prints the script in the report of the live run itself (control)' {
        $d = Read-MspkiResultsJson -Path $script:Own
        $r = & $script:Mod { param($f, $d) $f = Use-MspkiOutputFolder -Path $f; Write-MspkiRunReport -Folder $f -RunInfo $d.RunInfo -Inventory $d.Inventory -Findings @($d.Findings) -ExitCode ([int]$d.ExitCode) } (Join-Path $TestDrive 'live-report') $d
        [System.IO.File]::ReadAllText($r.HtmlPath) | Should -Match 'Fix script for a confirmed cause'
    }
    It 'lets only the engine''s own run write a report without -SavedReport (static)' {
        $calls = @(Get-ChildItem -Path (Join-Path $script:RepoRoot 'src') -Recurse -Filter '*.ps1' | Select-String -Pattern '\bWrite-MspkiRunReport\s+-' | Where-Object { $_.Line -notmatch '-SavedReport' })
        @($calls | ForEach-Object { $_.Path | Split-Path -Leaf }) | Should -Be @('Start-MspkiHealthCheck.ps1')
    }
}

Describe 'D28: every window path asks for the run on show (static)' {
    It 'passes -SavedReport or Live wherever the window works out or opens a fix script' {
        $text = (Get-ChildItem -Path $script:GuiFolder -Filter 'Gui*.ps1' | Where-Object { $_.Name -ne 'GuiFix.ps1' } | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName) }) -join "`n"
        $bad = @([regex]::Matches($text, '(?<!-Name )(Get-MspkiGuiFixSheet|Get-MspkiFixScriptView|Get-MspkiFixScriptState|Get-MspkiGuiFixMap) -[^\r\n]*') | Where-Object { $_.Value -notmatch '-SavedReport' } | ForEach-Object { $_.Value })
        $bad | Should -BeNullOrEmpty
        $text | Should -Match "Kind Fix -Options @\{ Findings = \`$findings; Live = \[bool\]\(Test-MspkiGuiLiveShown\) \}"
    }
}
