# Developer-only: TESTING.md steps 3 to 5 as scripted scenarios (test round 0). Dot-sourced after TesterUia.ps1 and TesterSteps.ps1.

# ======================================================================== keyboard helpers for the page content (blind to UI Automation, A-1)
function Get-TesterFocusRegion {
    <# Where the keyboard focus is, as far as UI Automation can tell: nav, bar, palette, or 'page' (inside a page: UIA reports the bare window). #>
    $f = $null; try { $f = $script:AE::FocusedElement } catch { }
    if (-not $f) { return 'none' }
    try {
        if ($f.Current.ProcessId -ne $script:TesterState.Process.Id) { return 'other-app' }
        $id = $f.Current.AutomationId; $ct = $f.Current.ControlType
        if ($id -eq 'NavList') { return 'nav' }
        if ($id -eq 'PaletteList') { return 'palette' }
        if ($ct -eq $script:CT::ListItem) {
            $par = [System.Windows.Automation.TreeWalker]::RawViewWalker.GetParent($f)
            if ($par -and $par.Current.AutomationId -eq 'NavList') { return 'nav' }
            if ($par -and $par.Current.AutomationId -eq 'PaletteList') { return 'palette' }
        }
        if ($id -in @('BtnRun', 'BtnCancel', 'BtnOpenResults', 'BtnOpenReport', 'BtnOpenFolder', 'TglExplain', 'Hd')) { return 'bar' }
        if ($id -eq 'PaletteText') { return 'palette' }
        if ($ct -eq $script:CT::Window) { return 'page' }
        return ('other:{0}:{1}' -f $ct.ProgrammaticName, $f.Current.Name)
    } catch { return 'unknown' }
}

function Test-TesterInPage {
    <# True when the focus is inside page content. Before A-1 was fixed UIA reported the bare window ('page'); since then it reports the
       control itself ('other:<type>:<name>'), which is also inside a page (nav, bar and palette are named above). #>
    param([string]$Region = '')
    if (-not $Region) { $Region = Get-TesterFocusRegion }
    return ($Region -eq 'page' -or $Region -like 'other:*')
}

function Move-TesterFocusRegion {
    <# F6 until the focus is in the navigation column, then F6 -Hops more times (1 = command bar, 2 = page content, 3 = details pane). #>
    param([int]$Hops = 2)
    Set-TesterForeground
    for ($i = 0; $i -lt 6; $i++) { if ((Get-TesterFocusRegion) -eq 'nav') { break }; Send-TesterKeys '{F6}' -KeepFocus -AfterMs 200 }
    $atNav = (Get-TesterFocusRegion) -eq 'nav'
    for ($i = 0; $i -lt $Hops; $i++) { Send-TesterKeys '{F6}' -KeepFocus -AfterMs 250 }
    if ($Hops -ge 2) { for ($i = 0; $i -lt 4 -and -not (Test-TesterInPage); $i++) { Send-TesterKeys '{F6}' -KeepFocus -AfterMs 250 } }
    if ($Hops -ge 2 -and -not (Test-TesterInPage)) { Write-TesterLog "F6 did not reach the page content (focus: $(Get-TesterFocusRegion))" }
    return $atNav
}

function Get-TesterChildProcesses { try { return @(Get-CimInstance Win32_Process -Filter ("ParentProcessId={0}" -f $script:TesterState.Process.Id) | ForEach-Object { '{0}:{1}' -f $_.ProcessId, $_.Name }) } catch { return @() } }

function Find-TesterBySpace {
    <# Tabs through the focused region and presses Space on each stop, watching what changes: the clipboard (a copy button) or the
       run's gui-state.json (a check box). Harmless: Space never follows a link. Returns what it found. #>
    param([string]$StateFile, [int]$MaxTabs = 40, [switch]$WantCheck, [switch]$WantCopy, [switch]$NoTab)
    $found = [pscustomobject]@{ Copy = ''; CopyAll = ''; CopyTab = -1; CheckTab = -1; StateAfter = ''; Tabs = 0; Children = @() }
    $kids0 = Get-TesterChildProcesses
    for ($k = 1; $k -le $MaxTabs; $k++) {
        if (-not $NoTab) { Send-TesterKeys '{TAB}' -KeepFocus -AfterMs 150 }
        $reg = Get-TesterFocusRegion
        if (-not (Test-TesterInPage $reg)) { continue }
        Set-TesterClipboard 'TESTER-SENTINEL'
        $st0 = $(if ($StateFile -and (Test-Path -LiteralPath $StateFile)) { [System.IO.File]::ReadAllText($StateFile) } else { '' })
        Send-TesterKeys ' ' -KeepFocus -AfterMs 350
        $clip = Get-TesterClipboard
        $st1 = $(if ($StateFile -and (Test-Path -LiteralPath $StateFile)) { [System.IO.File]::ReadAllText($StateFile) } else { '' })
        if ($clip -and $clip -ne 'TESTER-SENTINEL') {
            if (($clip.Trim() -split "`n").Count -gt 1) { if (-not $found.CopyAll) { $found.CopyAll = $clip } }
            elseif (-not $found.Copy) { $found.Copy = $clip; $found.CopyTab = $k; Write-TesterLog "Space-probe: copy button at Tab $k" }
        }
        if ($st1 -ne $st0 -and $found.CheckTab -lt 0) { $found.CheckTab = $k; $found.StateAfter = $st1; Write-TesterLog "Space-probe: check box at Tab $k" }
        $found.Tabs = $k
        if ((-not $WantCopy -or $found.Copy) -and (-not $WantCheck -or $found.CheckTab -ge 0)) { break }
    }
    $found.Children = @(Get-TesterChildProcesses | Where-Object { $kids0 -notcontains $_ })
    return $found
}

function Get-TesterDetailsText {
    <# OCR of the window; Right = the lines in the right-hand details pane (right 45% of the window). #>
    param([string]$Label)
    $s = Get-TesterScreenText -Label $Label
    $w = $script:TesterState.Window.Current.BoundingRectangle.Width
    $right = @($s.Lines | Where-Object { $_.X -gt ($w * 0.505) } | Sort-Object Y | ForEach-Object { $_.Text }) -join "`n"
    return [pscustomobject]@{ Shot = $s.Shot; All = $s.Text; Right = $right; Lines = $s.Lines }
}

function Get-TesterCount {
    param([string]$Text)
    return [regex]::Match(($Text -replace '\s+', ' '), '(?i)\b\d+\s+(of\s+\d+\s+)?(findings|results|objects|shown)\b').Value
}

function Get-TesterQuery { param([string]$Text) return ((($Text -replace '[^\w\s\-\.]', ' ' -split '\s+' | Where-Object { $_.Length -gt 2 }) | Select-Object -First 4) -join ' ') }

# ======================================================================== step 3: what to do about a problem
function Invoke-TesterStep3 {
    Set-TesterStep '3-what-to-do'
    Send-TesterKeys '^1' -AfterMs 800
    [void](Move-TesterFocusRegion -Hops 2)
    for ($i = 0; $i -lt 4; $i++) { Send-TesterKeys '{PGUP}' -KeepFocus -AfterMs 200 }
    Start-Sleep -Milliseconds 400
    $o = Get-TesterScreenText -Label 'overview-actions'
    $ls = @($o.Lines | Sort-Object Y, X)
    $idx = -1; for ($i = 0; $i -lt $ls.Count; $i++) { if ($ls[$i].Text -match 'What to do next') { $idx = $i; break } }
    $action = ''
    if ($idx -ge 0) { $hy = $ls[$idx].Y; $ww = $script:TesterState.Window.Current.BoundingRectangle.Width; $action = @($ls | Where-Object { $_.Y -gt ($hy + 4) -and $_.X -gt ($ww * 0.33) -and $_.X -lt ($ww * 0.72) -and $_.Text.Length -gt 20 -and $_.Text -notmatch '^(Most |Show all)' } | Sort-Object Y | Select-Object -First 1 | ForEach-Object { $_.Text }) -join '' }
    Write-TesterLog "First action (OCR): $action"
    $opened = $false; $how = 'palette'
    if ($action) {
        [void](Invoke-TesterPalette -Query (Get-TesterQuery $action))
        Start-Sleep -Milliseconds 900
        $opened = ((Get-TesterNavPage) -eq 'Findings')
        if ((Get-TesterFocusRegion) -eq 'palette' -or -not (Find-TesterById -Id 'PaletteText').Current.IsOffscreen) { Write-TesterLog 'Palette still open (no match for the action title): Esc'; Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 400 }
    }
    if (-not $opened) {
        $how = 'Findings page, first row'
        Write-TesterLog 'Palette did not open the action; using the Findings page instead (TESTING.md allows either)'
        Send-TesterKeys '^2' -AfterMs 800
        [void](Move-TesterFocusRegion -Hops 2)
        Send-TesterKeys '^{HOME}' -KeepFocus -AfterMs 600
        Write-TesterLog 'Findings: first row selected with Ctrl+Home'
        Start-Sleep -Milliseconds 600
    }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $d = $null
    while ($sw.ElapsedMilliseconds -lt 8000) { $d = Get-TesterDetailsText -Label 'details'; if ($d.Right -match 'What to do about it|Likely causes|How to confirm') { break }; Start-Sleep -Milliseconds 300 }
    Add-TesterTiming -What 'Time to open the details of a finding (until "What to do about it" is on screen, incl. OCR)' -Ms $sw.ElapsedMilliseconds
    # Since A-1 was fixed the details pane is in the UIA tree: add its text (also below the fold) to what OCR read on screen.
    try { $uiaDetails = Get-TesterTextBlob -IncludeOffscreen; if ($d -and $uiaDetails -match 'What to do about it') { $d.Right = $d.Right + "`n" + $uiaDetails } } catch { }
    $need = @('What to do about it', 'Most likely|Most common|Possible', 'How to confirm', '(?i)fix', '(?i)who', '(?i)source')
    $have = @($need | Where-Object { $d.Right -match $_ })
    Add-TesterCheck -Id '3.2-walkthrough' -Expect 'What to do about it: meaning, likely causes in order, observed facts, how to check, how to fix, who fixes, sources' -Result $(if ($have.Count -ge 5) { 'Pass' } else { 'Fail' }) -Seen ("opened via {0}; action '{1}'; parts found {2}/6: {3}; details OCR: {4}" -f $how, $action, $have.Count, ($have -join ', '), (($d.Right -split "`n" | Select-Object -First 30) -join ' | ')) -Shot $d.Shot
    $ml = $d.Right -match 'Most likely'
    $obs = $d.Right -match 'Observed in this run'
    Add-TesterCheck -Id '3.3-most-likely' -Expect 'A cause marked Most likely shows "Observed in this run" (otherwise it says Most common)' -Result $(if (-not $ml -or $obs) { 'Pass' } else { 'Fail' }) -Seen ("Most likely on screen: {0}; Observed in this run on screen: {1}; Most common: {2}" -f $ml, $obs, ($d.Right -match 'Most common')) -Shot $d.Shot
    # 3.4 / 3.5 copy a check and tick one (Space-probing in the details pane)
    $run = Get-TesterLatestRun
    $stateFile = Join-Path $run.Folder 'gui-state.json'
    if ($d.Right -notmatch 'What to do about it|How to confirm') { Add-TesterCheck -Id '3.4-copy' -Expect 'Copy a check' -Result 'Fail' -Seen 'details pane with the walkthrough not open; the Space probe was skipped (it would toggle filters)'; return }
    [void](Move-TesterFocusRegion -Hops 3)
    $sp = Find-TesterBySpace -StateFile $stateFile -WantCopy -WantCheck -MaxTabs 45
    $d2 = Get-TesterDetailsText -Label 'details-after-copy'
    $clipLine = ($sp.Copy -split "`n")[0].Trim()
    $probe = $(if ($clipLine.Length -gt 24) { $clipLine.Substring(0, 24) } else { $clipLine })
    $onScreen = [bool]$probe -and (($d2.All -replace '\s+', ' ') -like ('*' + ($probe -replace '\s+', ' ') + '*'))
    Add-TesterCheck -Id '3.4-copy' -Expect 'The copy button next to a check puts the text you saw on the clipboard, and nothing runs' -Result $(if ($sp.Copy -and $onScreen -and $sp.Children.Count -eq 0) { 'Pass' } elseif ($sp.Copy -and $sp.Children.Count -eq 0) { 'Info' } else { 'Fail' }) -Seen ("clipboard: '{0}'; same text on screen (OCR, first 24 chars): {1}; new child processes of the window: {2}; copy-all seen: {3}; Tabs tried {4}" -f $sp.Copy, $onScreen, (($sp.Children) -join ','), [bool]$sp.CopyAll, $sp.Tabs) -Shot $d2.Shot
    Add-TesterCheck -Id '3.5-tick' -Expect 'Ticking a check box keeps the mark with the run (gui-state.json)' -Result $(if ($sp.CheckTab -ge 0 -and $sp.StateAfter) { 'Pass' } else { 'Fail' }) -Seen ("gui-state.json after the tick: {0}" -f ($sp.StateAfter -replace '\s+', ' '))
    $s3 = [pscustomobject]@{ Action = $action; How = $how; Results = $run.Results; State = $sp.StateAfter; CheckTab = $sp.CheckTab }
    $script:TesterState | Add-Member -NotePropertyName Step3 -NotePropertyValue $s3 -Force
    $s3 | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $script:TesterState.Evidence 'step3.json') -Encoding UTF8
    # 3.3 no "how to check" step asks for a change (from the run's own diagnosis data)
    $r = Read-TesterResults $run.Results
    $bad = @(); $nChecks = 0
    foreach ($fd in @($r['Findings'])) {
        $dg = $fd['Diagnosis']; if (-not $dg) { continue }
        foreach ($c in @($dg['Causes'])) {
            if (-not $c) { continue }
            foreach ($chk in @($c['Confirm'])) {
                if (-not $chk) { continue }
                $t = $(if ($chk -is [string]) { $chk } else { (New-Object System.Web.Script.Serialization.JavaScriptSerializer).Serialize($chk) })
                $nChecks++
                if ($t -match '(?i)(\bSet-\w|\bRemove-\w|\bNew-Item\b|\bRestart-\w|\bStop-Service|\bStart-Service|-setreg|-delreg|-installcert|-addstore|-delstore|\bnet (stop|start)\b|\bEnable-\w|\bDisable-\w)') { $bad += $t }
            }
        }
    }
    Add-TesterCheck -Id '3.3-read-only-checks' -Expect 'No "how to check" step asks you to change anything' -Result $(if ($bad.Count -eq 0 -and $nChecks -gt 0) { 'Pass' } else { 'Fail' }) -Seen ("{0} checks in the run's diagnosis data; ones that look like changes: {1}" -f $nChecks, (($bad | Select-Object -Unique -First 5) -join ' || '))
}

function Invoke-TesterStep3b {
    <# 3.5 continued (in a NEW window): open the same run with Ctrl+O and see that the box is still ticked. Needs -Step3File. #>
    Set-TesterStep '3.5-persist'
    $s3 = $script:TesterState.Step3
    if (-not $s3) { $p = Join-Path $script:TesterState.Evidence 'step3.json'; if (Test-Path $p) { $s3 = Get-Content $p -Raw | ConvertFrom-Json } }
    if (-not $s3 -or $s3.CheckTab -lt 0) { Add-TesterCheck -Id '3.5-persist' -Expect 'After a restart the box is still ticked' -Result 'Fail' -Seen 'no check box was ticked in step 3'; return }
    $ok = Open-TesterResultsFile -Path $s3.Results
    Start-Sleep -Seconds 3
    [void](Get-TesterScreenText -Label 'reopened')
    if ($s3.How -eq 'palette' -and $s3.Action) { [void](Invoke-TesterPalette -Query (Get-TesterQuery $s3.Action)) }
    else { Send-TesterKeys '^2' -AfterMs 800; [void](Move-TesterFocusRegion -Hops 2); Send-TesterKeys '^{HOME}' -KeepFocus -AfterMs 600 }
    Start-Sleep -Milliseconds 900
    $stateFile = Join-Path (Split-Path -Parent $s3.Results) 'gui-state.json'
    [void](Move-TesterFocusRegion -Hops 3)
    for ($k = 1; $k -le $s3.CheckTab; $k++) { Send-TesterKeys '{TAB}' -KeepFocus -AfterMs 120 }
    $before = [System.IO.File]::ReadAllText($stateFile)
    $shot = Save-TesterShot -Label 'reopened-details'
    $sp = Find-TesterBySpace -StateFile $stateFile -WantCheck -MaxTabs 1 -NoTab
    $after = $sp.StateAfter
    if ($sp.CheckTab -ge 0) { Send-TesterKeys ' ' -KeepFocus -AfterMs 500 }
    $final = [System.IO.File]::ReadAllText($stateFile)
    $wasTicked = ($after -and $after -ne $before -and $final -eq $before)
    Add-TesterCheck -Id '3.5-persist' -Expect 'Close, start again, open the same run (Ctrl+O): the box is still ticked' -Result $(if ($ok -and $before -eq $s3.State -and $wasTicked) { 'Pass' } else { 'Fail' }) -Seen ("opened by Ctrl+O: {0}; state on disk unchanged since step 3: {1}; the same box unticked by Space and ticked again: {2}; state after the untick: {3}" -f $ok, ($before -eq $s3.State), $wasTicked, ($after -replace '\s+', ' ')) -Shot $shot
}

# ======================================================================== step 4: findings
function Invoke-TesterStep4 {
    Set-TesterStep '4-findings'
    Send-TesterKeys '^2' -AfterMs 700
    $all = Get-TesterScreenText -Label 'findings-all'
    $cnt0 = Get-TesterCount $all.Text
    Send-TesterKeys '^f' -AfterMs 300
    [System.Windows.Forms.SendKeys]::SendWait('crl'); Start-Sleep -Milliseconds 900
    $f1 = Get-TesterScreenText -Label 'findings-search-crl'
    $cnt1 = Get-TesterCount $f1.Text
    $rows = @($f1.Lines | Where-Object { $_.Text -match '(?i)crl' }).Count
    Add-TesterCheck -Id '4.1-search' -Expect 'Typing a word in the search box filters the list' -Result $(if ($rows -ge 2 -and $cnt1 -ne $cnt0) { 'Pass' } else { 'Fail' }) -Seen ("count before '{0}', after 'crl' '{1}'; {2} lines mention CRL" -f $cnt0, $cnt1, $rows) -Shot $f1.Shot
    Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 700
    $f2 = Get-TesterScreenText -Label 'findings-esc'
    $cnt2 = Get-TesterCount $f2.Text
    Add-TesterCheck -Id '4.4-clear' -Expect 'Esc clears the search; the full list comes back' -Result $(if ($cnt2 -and $cnt2 -eq $cnt0) { 'Pass' } else { 'Fail' }) -Seen ("count after Esc '{0}' (before '{1}')" -f $cnt2, $cnt0) -Shot $f2.Shot
    [void](Move-TesterFocusRegion -Hops 2)
    Send-TesterKeys '^{HOME}' -KeepFocus -AfterMs 300
    Set-TesterClipboard 'TESTER-SENTINEL'
    Send-TesterKeys '+{DOWN}' -KeepFocus -AfterMs 200
    Send-TesterKeys '^c' -KeepFocus -AfterMs 500
    $clip = Get-TesterClipboard
    $nl = @($clip.Trim() -split "`n").Count
    Add-TesterCheck -Id '4.2-ctrl-c' -Expect 'Select several rows and press Ctrl+C: the rows are copied' -Result $(if ($clip -ne 'TESTER-SENTINEL' -and $nl -ge 2) { 'Pass' } else { 'Fail' }) -Seen ("clipboard ({0} lines): {1}" -f $nl, ($clip.Substring(0, [Math]::Min(300, $clip.Length)))) -Shot 'auto'
    Set-TesterClipboard 'TESTER-SENTINEL'
    Send-TesterKeys '+{F10}' -KeepFocus -AfterMs 800
    $menu = $null
    foreach ($w in @($script:AE::RootElement.FindAll($script:TS::Children, (New-Object System.Windows.Automation.PropertyCondition($script:AE::ProcessIdProperty, $script:TesterState.Process.Id))))) {
        $m = $w.FindFirst($script:TS::Subtree, (New-Object System.Windows.Automation.PropertyCondition($script:AE::ControlTypeProperty, $script:CT::Menu)))
        if ($m) { $menu = $m; break }
    }
    $mitems = @(); if ($menu) { $mitems = @(Find-TesterAll -Root $menu -Type MenuItem) }
    $shotMenu = Save-TesterShot -Label 'context-menu'
    $copyItem = @($mitems | Where-Object { $_.Current.Name -match '^Copy' } | Select-Object -First 1)
    if ($copyItem) { [void](Invoke-TesterElement $copyItem[0]); Start-Sleep -Milliseconds 500 } else { Send-TesterKeys '{ESC}' -KeepFocus }
    $clip2 = Get-TesterClipboard
    Add-TesterCheck -Id '4.2-context-copy' -Expect 'Right-click (here Shift+F10) a row and copy it' -Result $(if ($clip2 -and $clip2 -ne 'TESTER-SENTINEL') { 'Pass' } else { 'Fail' }) -Seen ("menu found by UIA: {0}; items: {1}; clipboard: {2}" -f [bool]$menu, (($mitems | ForEach-Object { $_.Current.Name }) -join ', '), ($clip2.Substring(0, [Math]::Min(200, $clip2.Length)))) -Shot $shotMenu
    $run = Get-TesterLatestRun
    $csv0 = @(Get-ChildItem -LiteralPath $run.Folder -Filter *.csv | ForEach-Object { $_.Name })
    [void](Invoke-TesterPalette -Query 'Export the filtered findings')
    Start-Sleep -Milliseconds 1000
    $toast = Get-TesterToasts
    $csv1 = @(Get-ChildItem -LiteralPath $run.Folder -Filter *.csv | Where-Object { $csv0 -notcontains $_.Name })
    $dlg = Find-TesterDialog -TimeoutSec 1
    Add-TesterCheck -Id '4.3-export' -Expect 'Export filtered view: a notice at the bottom right says where the CSV was written (inside the run folder)' -Result $(if ($csv1.Count -ge 1 -and -not $dlg) { 'Pass' } else { 'Fail' }) -Seen ("new CSV in the run folder: {0}; notice: {1}; message box: {2}" -f (($csv1 | ForEach-Object { $_.Name }) -join ','), ($toast -replace "`n", ' | '), [bool]$dlg) -Shot 'auto'
    $r = Read-TesterResults $run.Results
    $conf = @($r['Findings'] | ForEach-Object { $_['Confidence'] } | Group-Object | ForEach-Object { '{0}={1}' -f $_.Name, $_.Count })
    $odd = @($r['Findings'] | Where-Object { @('Confirmed', 'Referenced', 'Inferred', 'Unknown') -notcontains $_['Confidence'] })
    Add-TesterCheck -Id '4.good-confidence' -Expect 'Every result says how sure it is: Confirmed, Referenced, Inferred or Unknown (TESTING.md since B-12)' -Result $(if ($odd.Count -eq 0) { 'Pass' } else { 'Fail' }) -Seen ("confidence values: {0}; other values: {1} ({2})" -f ($conf -join ', '), $odd.Count, ((@($odd | ForEach-Object { $_['Confidence'] }) | Sort-Object -Unique) -join ','))
    $vis = @('Confirmed', 'Referenced', 'Inferred' | Where-Object { $all.Text -match $_ })
    Add-TesterCheck -Id '4.good-confidence-shown' -Expect 'The confidence is shown in the list' -Result $(if ($vis.Count -ge 1) { 'Pass' } else { 'Info' }) -Seen ("words on screen: {0} (the list shows confidence as an icon; the word is in the details and the tool tip)" -f ($vis -join ', ')) -Shot $all.Shot
    Add-TesterCheck -Id '4.1-chips-sort' -Expect 'Status chips, Severity/Category/Confidence lists, Group by category, column sort' -Result 'Human' -Seen 'Not automated: these controls are inside the page and not reachable by UI Automation (A-1); a column heading needs a mouse.'
}

# ======================================================================== step 5: discovery map
function Invoke-TesterStep5 {
    Set-TesterStep '5-map'
    Send-TesterKeys '^4' -AfterMs 1500
    $m0 = Get-TesterScreenText -Label 'map'
    Add-TesterCheck -Id '5.1-map' -Expect 'The map of the PKI: each CA, the addresses it publishes and the servers behind them' -Result $(if ($m0.Text -match '(?i)CA' -and $m0.Text -match '(?i)ldap|http|CDP|AIA') { 'Pass' } else { 'Fail' }) -Seen (($m0.Text -split "`n" | Select-Object -First 40) -join ' | ') -Shot $m0.Shot
    $h0 = (Get-FileHash -LiteralPath (Join-Path $script:TesterState.Evidence "shots\$($m0.Shot)")).Hash
    Send-TesterKeys '^{ADD}' -AfterMs 700; $zin = Save-TesterShot -Label 'map-zoom-in'
    Send-TesterKeys '^{SUBTRACT}' -AfterMs 300; Send-TesterKeys '^{SUBTRACT}' -AfterMs 700; $zout = Save-TesterShot -Label 'map-zoom-out'
    Send-TesterKeys '^0' -AfterMs 900; $zfit = Save-TesterShot -Label 'map-fit'
    $hs = @($zin, $zout, $zfit | ForEach-Object { (Get-FileHash -LiteralPath (Join-Path $script:TesterState.Evidence "shots\$_")).Hash })
    $nd = @($hs | Sort-Object -Unique).Count
    Add-TesterCheck -Id '5.2-zoom' -Expect 'Zoom with Ctrl+plus / Ctrl+minus, fit with Ctrl+0' -Result $(if ($nd -ge 3 -and $hs[0] -ne $h0) { 'Pass' } else { 'Fail' }) -Seen ("distinct pictures after zoom in / out / fit: {0} of 3 (numeric keypad plus/minus); mouse wheel and drag not automated (no mouse)" -f $nd) -Shot $zin
    [void](Invoke-TesterPalette -Query 'Show only problems on the map'); Start-Sleep -Milliseconds 1200
    $mp = Get-TesterScreenText -Label 'map-only-problems'
    Add-TesterCheck -Id '5.3-only-problems' -Expect 'Only problems: only failing, warning and could-not-check objects stay, with the path to them' -Result $(if ($mp.Text -ne $m0.Text) { 'Pass' } else { 'Fail' }) -Seen ("OCR lines: all {0}, only problems {1}: {2}" -f $m0.Lines.Count, $mp.Lines.Count, (($mp.Text -split "`n" | Select-Object -First 25) -join ' | ')) -Shot $mp.Shot
    Send-TesterKeys '{ESC}' -AfterMs 900
    $me = Get-TesterScreenText -Label 'map-after-esc'
    Add-TesterCheck -Id '5.3-esc' -Expect 'Esc clears Only problems' -Result $(if ($me.Text -ne $mp.Text) { 'Pass' } else { 'Fail' }) -Seen ("OCR lines after Esc {0} (all {1}, only problems {2})" -f $me.Lines.Count, $m0.Lines.Count, $mp.Lines.Count) -Shot $me.Shot
    Send-TesterKeys '^f' -AfterMs 300; [System.Windows.Forms.SendKeys]::SendWait('ndes'); Start-Sleep -Milliseconds 1000
    $ms = Get-TesterScreenText -Label 'map-search-ndes'
    Add-TesterCheck -Id '5.4-search' -Expect 'Ctrl+F and part of a host name: the map shows the matches' -Result $(if ($ms.Text -match '(?i)ndes' -and $ms.Text -ne $me.Text) { 'Pass' } else { 'Fail' }) -Seen (($ms.Text -split "`n" | Where-Object { $_ -match '(?i)ndes|match' } | Select-Object -First 8) -join ' | ') -Shot $ms.Shot
    Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 600
    [void](Move-TesterFocusRegion -Hops 2)
    Send-TesterKeys '{TAB}' -KeepFocus -AfterMs 300
    if (-not (Test-TesterInPage)) { Write-TesterLog "5.5: focus not in the map ($(Get-TesterFocusRegion)); not pressing Enter"; Send-TesterKeys '{F6}' -KeepFocus -AfterMs 300 }
    Send-TesterKeys '{ENTER}' -KeepFocus -AfterMs 1000
    $md = Get-TesterDetailsText -Label 'map-node-details'
    Add-TesterCheck -Id '5.5-node' -Expect 'Select a node (keyboard: Tab, Enter): its details open on the right' -Result $(if ($md.Right.Length -gt 80 -and $md.Right -notmatch 'Nothing selected') { 'Pass' } else { 'Fail' }) -Seen (($md.Right -split "`n" | Select-Object -First 15) -join ' | ') -Shot $md.Shot
    [void](Invoke-TesterPalette -Query 'Replay discovery'); Start-Sleep -Milliseconds 1500
    $mr = Get-TesterScreenText -Label 'map-replay'
    Start-Sleep -Seconds 6
    $run = Get-TesterLatestRun
    $png0 = @(Get-ChildItem -LiteralPath $run.Folder -Filter 'discovery-map-*.png' | ForEach-Object { $_.Name })
    [void](Invoke-TesterPalette -Query 'Export the map as an image'); Start-Sleep -Milliseconds 2000
    $toast = Get-TesterToasts
    $png1 = @(Get-ChildItem -LiteralPath $run.Folder -Filter 'discovery-map-*.png' | Where-Object { $png0 -notcontains $_.Name })
    Add-TesterCheck -Id '5.5-replay-export' -Expect 'Replay plays the discovery again; Export saves the map as a PNG in the run folder' -Result $(if ($png1.Count -ge 1 -and $mr.Text -ne $me.Text) { 'Pass' } else { 'Fail' }) -Seen ("replay changed the picture: {0}; new PNG: {1} ({2} bytes); notice: {3}" -f ($mr.Text -ne $me.Text), (($png1 | ForEach-Object { $_.Name }) -join ','), (($png1 | Measure-Object Length -Sum).Sum), ($toast -replace "`n", ' | ')) -Shot $mr.Shot
    Add-TesterCheck -Id '5.6-tree' -Expect 'Choose Tree: the same objects as an indented list' -Result 'Human' -Seen 'The Map/Tree switch is inside the page (not reachable by name, A-1) and has no palette command or shortcut.'
}
