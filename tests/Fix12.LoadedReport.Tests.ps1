# FIX-12 V2-01, owner decisions D39 and D40 (CLAUDE.md).
# D39: for a results file opened from disk, "Open report" (the button and the palette's "Open the HTML report") builds a FRESH read-only
# report from the loaded data, with no fix-script text and the read-only line; it never opens a report file found beside the loaded file.
# VERIFY-2 proved the hole: a report.html beside the opened file (the app's own earlier save, an edited file, a foreign file) printed the
# full text of every fix script the earlier run offered. Here a report.html full of script text is planted beside each file, and each
# file is opened in the three ways of VERIFY-2 (Open results, History, the background open): 9 states. In every state both ways to the
# report must hand the planted report out never, and the report they do open must hold no script. A live run is the control: it opens
# its own report, which does print its (non-removal) scripts.
# D40: no report from any run, live or loaded, ever holds removal-script text. Proven on the live report with every removal entry made
# Offerable in memory and its cause confirmed with proof, so that the gate would let it through.
# Nothing here runs a script text. Example names only; files in TestDrive.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    $script:Mod = Get-Module MspkiHealthCheck
    $base = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    # A repair the run confirmed (RP-01) and a removal with its proof (RP-04), stamped by the product's own writer.
    $extra = & $script:Mod {
        $common = @{ Sources = @('Test'); Confidence = 'Confirmed'; Stage = 'Analysis'; Evidence = @('Test data (example names).') }
        $one = New-MspkiFinding @common -Category 'CA' -Target 'Example-Sub-CA2' -RelatedCA 'Example-Sub-CA2' -Status 'Fail' -StatusCode 'SERVICE_STOPPED' -Message 'Certificate Services on sub-ca02.corp.example.test is stopped.'
        Add-MspkiConfirmedCause -Finding $one -Cause 'ca-service-stopped' -Evidence 'The state of Certificate Services was read on the CA host sub-ca02.corp.example.test in this run: Stopped.'
        $rm = New-MspkiFinding @common -Category 'Hierarchy' -Target '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567' -RelatedCA 'Example Issuing CA 01' -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Message 'A certificate with the name of Example Issuing CA 01 (valid to 2027-01-01) that the CA itself does not list is in NTAuth but not in the AIA container: a leftover of an earlier installation that is still trusted for logon.'
        $proof = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example Issuing CA 01' -CaAnswered $true -CaListsCertificate $false -InAia $false -Thumbprint '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567'
        Add-MspkiConfirmedCause -Finding $rm -Cause 'ca-installation-retired' -Evidence $proof.Evidence -Proof $proof
        $n = 0
        foreach ($f in @($one, $rm)) { $n++; $f.Id = 'F96{0:00}' -f $n; $f | Add-Member -NotePropertyName EntityIds -NotePropertyValue @() -Force }
        [void](Set-MspkiFindingKey -Findings @($one, $rm))
        @($one, $rm)
    }
    $base.Findings = @($base.Findings) + @($extra)
    $script:OutRoot = Join-Path $TestDrive 'out'
    $script:Planted = 'PLANTED-FIX-SCRIPT-TEXT-0451'
    $plant = '<!DOCTYPE html><html><body><div class="fx"><h4>Fix script for a confirmed cause</h4><pre class="fxs">' + $script:Planted + '</pre></div></body></html>'
    $write = {
        param([string]$Name, $Doc)
        $folder = Join-Path $script:OutRoot $Name
        [void][System.IO.Directory]::CreateDirectory($folder)
        $p = Join-Path $folder 'results.json'
        [System.IO.File]::WriteAllText($p, ($Doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
        # The report a file may carry beside it: here one that prints script text (VERIFY-2 V2-01).
        [System.IO.File]::WriteAllText((Join-Path $folder 'report.html'), $plant, (New-Object System.Text.UTF8Encoding($false)))
        return $p
    }
    $script:Own = & $write '20261208-090000' $base
    $foreign = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText($script:Own, [System.Text.Encoding]::UTF8))
    $foreign.RunInfo.ComputerName = 'web99.corp.example.test'; $foreign.RunInfo.UserContext = 'CORP\someone-else'
    $script:Foreign = & $write 'from-elsewhere' $foreign
    $edited = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText($script:Own, [System.Text.Encoding]::UTF8))
    foreach ($f in @($edited.Findings)) { if ([string]$f.Id -eq 'F9602') { $f.Status = 'Fail' } }
    $script:Edited = & $write 'edited' $edited
    # The live control's own report (the run's report.html, written as the engine writes it).
    $d = Read-MspkiResultsJson -Path $script:Own
    $script:LiveReport = (& $script:Mod { param($f, $d) $f = Use-MspkiOutputFolder -Path $f; Write-MspkiRunReport -Folder $f -RunInfo $d.RunInfo -Inventory $d.Inventory -Findings @($d.Findings) -ExitCode ([int]$d.ExitCode) } (Join-Path $script:OutRoot 'live-run') $d).HtmlPath

    # --- the real window, in its own STA runspace ------------------------------------------------------------------------------------
    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($folder, $module, $outRoot, $own, $foreign, $edited, $liveReport)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param($Text, $Title, $Icon) Write-Output ('MESSAGEBOX: ' + $Text) }
            # What the window hands to the shell is recorded here instead (nothing is opened on the desktop).
            $global:Fix12Opened = New-Object System.Collections.ArrayList
            function Open-MspkiGuiPath { param([AllowEmptyString()][string]$Path, [string]$What = 'item') [void]$global:Fix12Opened.Add([string]$Path) }
            $results = [ordered]@{}
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
            $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
            & $settle
            $probe = {
                param([string]$Label)
                $r = [ordered]@{ Label = $Label }
                $r.Live = [bool](Test-MspkiGuiLiveShown)
                & $settle
                $r.Enabled = [bool]$ui.BtnOpenReport.IsEnabled
                $r.Tip = [string]$ui.BtnOpenReport.ToolTip
                $global:Fix12Opened.Clear()
                $ui.BtnOpenReport.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
                & $settle
                $r.ButtonOpened = @($global:Fix12Opened)
                $global:Fix12Opened.Clear()
                Invoke-MspkiGuiCommand -Name 'report'
                & $settle
                $r.PaletteOpened = @($global:Fix12Opened)
                [pscustomobject]$r
            }
            # The live control: the run's findings handed over in memory, as the run's runspace does, with the run's own report.
            $g.MapSync = $true
            $d = Read-MspkiGuiResults -Path $own
            $live = [pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $liveReport); ResultsPath = (Join-Path (Split-Path -Parent $liveReport) 'results.json'); ReportPath = $liveReport }
            Show-MspkiGuiRunResult -Result $live; & $settle
            $results['live'] = & $probe 'live'
            # Each kind of file, by Open results (inline) and by History.
            foreach ($k in @(@('own', $own), @('foreign', $foreign), @('edited', $edited))) {
                Open-MspkiGuiResultsFile -Path $k[1]; & $settle
                $results[($k[0] + '-open')] = & $probe ($k[0] + '-open')
                Invoke-MspkiGuiHistoryTag -Tag ('open:' + $k[1]); & $settle
                $results[($k[0] + '-history')] = & $probe ($k[0] + '-history')
            }
            # The background open (Ctrl+O and History in the real window), and the report built by the worker.
            $g.MapSync = $false
            foreach ($k in @(@('own', $own), @('foreign', $foreign), @('edited', $edited))) {
                Open-MspkiGuiResultsFile -Path $k[1] -Background; & $settle
                $results[($k[0] + '-background')] = & $probe ($k[0] + '-background')
            }
            $win.Close()
            [pscustomobject]$results
        }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument($script:OutRoot).AddArgument($script:Own).AddArgument($script:Foreign).AddArgument($script:Edited).AddArgument($script:LiveReport)
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:W = @($out | Where-Object { $_ -isnot [string] })[-1]
    $script:States = @('own-open', 'own-history', 'own-background', 'foreign-open', 'foreign-history', 'foreign-background', 'edited-open', 'edited-history', 'edited-background')
    $script:Beside = @{}
    foreach ($p in @($script:Own, $script:Foreign, $script:Edited)) { $script:Beside[([System.IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $p) 'report.html'))).ToLowerInvariant()] = $true }
    $script:Check = {
        param([string]$Path)
        $Path | Should -Not -BeNullOrEmpty
        $script:Beside.ContainsKey(([System.IO.Path]::GetFullPath($Path)).ToLowerInvariant()) | Should -BeFalse -Because ('it must not open the report beside the file: ' + $Path)
        ([System.IO.Path]::GetFullPath($Path)).StartsWith(([System.IO.Path]::GetFullPath($script:OutRoot)), [System.StringComparison]::OrdinalIgnoreCase) | Should -BeTrue -Because 'the read-only report is written under the window''s output folder'
        Test-Path -LiteralPath $Path -PathType Leaf | Should -BeTrue
        $html = [System.IO.File]::ReadAllText($Path)
        $html | Should -Not -Match $script:Planted
        $html | Should -Not -Match 'class="fxs"'
        $html | Should -Not -Match 'Fix script for a confirmed cause'
        $html | Should -Match 'rebuilt from a results file'
    }
}

Describe 'D39 control: the live run opens its own report' {
    It 'opens the run''s own report.html, with its scripts' {
        $l = $script:W.live
        $l.Live | Should -BeTrue
        $l.Enabled | Should -BeTrue
        @($l.ButtonOpened) | Should -Be @($script:LiveReport)
        @($l.PaletteOpened) | Should -Be @($script:LiveReport)
        [System.IO.File]::ReadAllText($script:LiveReport) | Should -Match 'class="fxs"'
    }
}

Describe 'D39 (V2-01): "Open report" on a results file opened from disk builds a fresh read-only report' {
    It 'is enabled and says it builds a read-only report: <_>' -ForEach @('own-open', 'own-history', 'own-background', 'foreign-open', 'foreign-history', 'foreign-background', 'edited-open', 'edited-history', 'edited-background') {
        $p = $script:W.$_
        $p | Should -Not -BeNullOrEmpty
        $p.Live | Should -BeFalse
        $p.Enabled | Should -BeTrue
        $p.Tip | Should -Match 'read-only report'
        $p.Tip | Should -Match 'no fix script'
    }
    It 'opens a fresh report with no script text by the button, never the one beside the file: <_>' -ForEach @('own-open', 'own-history', 'own-background', 'foreign-open', 'foreign-history', 'foreign-background', 'edited-open', 'edited-history', 'edited-background') {
        $p = $script:W.$_
        @($p.ButtonOpened).Count | Should -Be 1
        & $script:Check @($p.ButtonOpened)[0]
    }
    It 'does the same from the palette: <_>' -ForEach @('own-open', 'own-history', 'own-background', 'foreign-open', 'foreign-history', 'foreign-background', 'edited-open', 'edited-history', 'edited-background') {
        $p = $script:W.$_
        @($p.PaletteOpened).Count | Should -Be 1
        & $script:Check @($p.PaletteOpened)[0]
    }
    It 'never hands out a file it did not write itself (static): the loaded file''s report path is not used for a file opened from disk' {
        $text = [System.IO.File]::ReadAllText((Join-Path $script:GuiFolder 'GuiApp.ps1'))
        $text | Should -Match 'function Open-MspkiGuiReport\b'
        $text | Should -Match 'BtnOpenReport\.Add_Click\(\{\s*Open-MspkiGuiReport\s*\}\)'
    }
}

Describe 'D40: no report holds removal-script text, live or loaded' {
    BeforeAll {
        # Every removal entry Offerable in this process's memory only (the catalog file is not changed), and a finding for each with
        # its cause confirmed WITH proof, so that the gate lets each one through: the report must still print none of them.
        $script:Removal = @(& $script:Mod { Get-MspkiFixScriptCatalog -Reload } | Where-Object { [string]$_.Class -eq 'Removal' })
        $offered = @{}
        foreach ($o in @(& $script:Mod { Get-MspkiFixScriptCatalog } | Where-Object { [string]$_.State -ceq 'Offerable' -and [string]$_.Class -ne 'Removal' })) { foreach ($ln in ([string]$o.Script -split "`r?`n")) { $offered[$ln.Trim()] = $true } }
        & $script:Mod { foreach ($e in @(Get-MspkiFixScriptCatalog)) { if ([string]$e.Class -eq 'Removal') { $e['State'] = 'Offerable' } } }
        $script:Findings = New-Object System.Collections.ArrayList
        $n = 0
        $reg = & $script:Mod { Get-MspkiFixCause }
        foreach ($e in $script:Removal) {
            # A cause the engine can never confirm (RP-33's) is never offered at all: nothing to let through.
            if ($reg[[string]$e.Repairs].ContainsKey('Confirmable') -and $reg[[string]$e.Repairs].Confirmable -eq $false) { continue }
            $n++
            $r = @($e.AppliesTo)[0]
            $code = $(if ($r.ContainsKey('StatusCode')) { [string]$r.StatusCode } else { 'CONFIG_MISMATCH' })
            $cat = $(if ($r.ContainsKey('Category')) { [string]$r.Category } else { 'CA' })
            # FIX-12: a removal entry is offered only on the finding it is about (its AppliesTo rule: code, category, topic, message).
            $msg = $(if ($r.ContainsKey('MessageLike')) { 'A certificate of Example Issuing CA 01' + ([string]$r.MessageLike).Trim('*') + ' (test data).' } else { 'A leftover of a retired CA (test data).' })
            $f = & $script:Mod {
                param($c, $k, $cause, $id, $m)
                $x = New-MspkiFinding -Category $c -Target 'Example Issuing CA 01' -RelatedCA 'Example Issuing CA 01' -Status 'Warning' -StatusCode $k -Sources 'Test' -Confidence 'Confirmed' -Message $m
                $proof = $(if ($cause -eq 'ca-installation-retired') { Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example Issuing CA 01' -CaAnswered $true -CaListsCertificate $false -InAia $false -Thumbprint '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567' }
                    else { Get-MspkiCaRetirementProof -Kind HostRetired -Subject 'Example Issuing CA 01' -HostName 'old-ca01.corp.example.test' -Dns ([pscustomobject]@{ State = 'NoSuchName'; Detail = 'd' }) -Directory ([pscustomobject]@{ State = 'NoAccount'; Detail = 'a' }) })
                Add-MspkiConfirmedCause -Finding $x -Cause $cause -Evidence 'Observed in this run (test data).' -Proof $proof
                $x.Id = $id
                $x
            } $cat $code ([string]$e.Repairs) ('F97{0:00}' -f $n) $msg
            $f | Add-Member -NotePropertyName Diagnosis -NotePropertyValue ([pscustomobject]@{ Topic = [string]$r.Topic; Title = 'A test topic'; Summary = ''; BasisNote = ''; Basis = 'Typical'; Causes = @(); Sources = @() }) -Force
            [void]$script:Findings.Add($f)
        }
        # What would give a removal script away: its script name and its own lines (longer than 30 characters, in no other offerable script).
        $script:Marks = @{}
        foreach ($e in $script:Removal) { $script:Marks[[string]$e.Id] = @([string]$e.ScriptName) + @(([string]$e.Script -split "`r?`n") | Where-Object { $_.Trim().Length -gt 30 -and -not $offered.ContainsKey($_.Trim()) } | ForEach-Object { $_.Trim() }) }
        $d = Read-MspkiResultsJson -Path $script:Own
        $script:LiveHtml = [System.IO.File]::ReadAllText((& $script:Mod { param($f, $d, $x) $f = Use-MspkiOutputFolder -Path $f; Write-MspkiRunReport -Folder $f -RunInfo $d.RunInfo -Inventory $d.Inventory -Findings (@($d.Findings) + @($x)) -ExitCode ([int]$d.ExitCode) } (Join-Path $TestDrive 'd40-live') $d @($script:Findings)).HtmlPath)
    }
    AfterAll { [void](& $script:Mod { Get-MspkiFixScriptCatalog -Reload }) }
    It 'has removal entries, each one let through by the gate (so the test is not empty)' {
        $script:Removal.Count | Should -BeGreaterOrEqual 7
        $script:Findings.Count | Should -BeGreaterOrEqual 6
        $script:Findings.Count | Should -BeGreaterOrEqual 6
        foreach ($f in $script:Findings) { @(& $script:Mod { param($x) Get-MspkiFixScriptView -Finding $x } $f | Where-Object { [bool]$_.IsRemoval }).Count | Should -BeGreaterThan 0 -Because $f.Id }
    }
    It 'prints no line of any removal script in the live run''s report (<_>)' -ForEach @('RP-04', 'RP-33', 'RP-37', 'RP-38', 'RP-39', 'RP-40', 'RP-41') {
        $script:Marks.ContainsKey($_) | Should -BeTrue
        @($script:Marks[$_]).Count | Should -BeGreaterThan 3
        foreach ($m in $script:Marks[$_]) { $script:LiveHtml.Contains((& $script:Mod { param($t) ConvertTo-MspkiHtmlText $t } $m)) | Should -BeFalse -Because ('"{0}" of {1}' -f $m, $_) }
    }
    It 'sends the reader to the window''s typed confirmation instead' {
        $script:LiveHtml | Should -Match 'This report does not print a removal script'
    }
    It 'prints none in the read-only reports the window built from the loaded files either' {
        foreach ($s in $script:States) {
            foreach ($path in @($script:W.$s.ButtonOpened) + @($script:W.$s.PaletteOpened)) {
                if (-not $path -or -not (Test-Path -LiteralPath $path)) { continue }
                $h = [System.IO.File]::ReadAllText($path)
                foreach ($id in $script:Marks.Keys) { foreach ($m in $script:Marks[$id]) { $h.Contains((& $script:Mod { param($t) ConvertTo-MspkiHtmlText $t } $m)) | Should -BeFalse -Because ('{0}: "{1}" of {2}' -f $s, $m, $id) } }
            }
        }
    }
}
