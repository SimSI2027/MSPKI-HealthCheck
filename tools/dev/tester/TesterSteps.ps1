# Developer-only: the TESTING.md steps as scripted scenarios (test round 0). Dot-sourced by Invoke-MspkiTesterRound.ps1 after TesterUia.ps1.
# Each "You should see" / "Good means" statement is one Add-TesterCheck with a screenshot and the text read from the window (OCR).
# Page content is read with OCR because it is not exposed to UI Automation (finding A-1); controls outside the pages (command bar,
# navigation, status bar, palette, tour, title bar) are found by their accessible names.

$script:BandPattern = 'Healthy|Needs attention|At risk|Critical|Partial|Not scored|Good|Fair|Poor'
$script:AreaNames = @('CA hierarchy', 'Revocation', 'Publication', 'Enrollment security', 'Enrollment services', 'Directory')

function Get-TesterNavPage {
    <# The page selected in the navigation column (UI Automation selection of the "Pages" list). #>
    $nav = Find-TesterElement -Name 'Pages' -Type List
    if (-not $nav) { return '' }
    try { $sel = $nav.GetCurrentPattern([System.Windows.Automation.SelectionPattern]::Pattern).Current.GetSelection(); if ($sel.Count) { return $sel[0].Current.Name } } catch { }
    return ''
}

function Get-TesterStatusText {
    $a = Find-TesterById -Id 'TxtStage'; $b = Find-TesterById -Id 'TxtTarget'; $c = Find-TesterById -Id 'TxtElapsed'; $d = Find-TesterById -Id 'TxtCount'
    $parts = foreach ($x in @($a, $b, $c, $d)) { if ($x) { try { $x.Current.Name } catch { } } }
    return (($parts | Where-Object { $_ }) -join ' | ')
}

function Invoke-TesterPalette {
    <# Ctrl+K, types the query, Enter. Returns @{ OpenMs; Items (texts of the first result rows); Picked }. -NoEnter leaves it open. #>
    param([Parameter(Mandatory = $true)][string]$Query, [switch]$NoEnter, [int]$Down = 0)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Send-TesterKeys -Keys '^k' -AfterMs 0
    $box = $null
    while ($sw.ElapsedMilliseconds -lt 5000) {
        $box = Find-TesterById -Id 'PaletteText'
        if ($box -and -not $box.Current.IsOffscreen) { break }
        Start-Sleep -Milliseconds 50
    }
    $openMs = $sw.ElapsedMilliseconds
    Add-TesterTiming -What 'Palette open (Ctrl+K until the search box is on screen)' -Ms $openMs
    [System.Windows.Forms.SendKeys]::SendWait(($Query -replace '([+^%~(){}\[\]])', '{$1}'))
    Start-Sleep -Milliseconds 500
    $items = @()
    $list = Find-TesterById -Id 'PaletteList'
    if ($list) { $items = @(Find-TesterAll -Root $list -Type ListItem | Select-Object -First 8 | ForEach-Object { $_.Current.Name }) }
    for ($i = 0; $i -lt $Down; $i++) { [System.Windows.Forms.SendKeys]::SendWait('{DOWN}'); Start-Sleep -Milliseconds 120 }
    if (-not $NoEnter) { [System.Windows.Forms.SendKeys]::SendWait('{ENTER}'); Start-Sleep -Milliseconds 700 }
    Write-TesterLog ("Palette '{0}': {1}" -f $Query, (($items | Select-Object -First 3) -join ' || '))
    return [pscustomobject]@{ OpenMs = $openMs; Items = $items; Picked = $(if ($items) { $items[0] } else { '' }) }
}

function Get-TesterLatestRun {
    <# The run on show: the results file the window opened (start parameter or Ctrl+O), else the newest run folder. #>
    $shown = $script:TesterState.Shown
    if ($shown -and (Test-Path -LiteralPath $shown)) {
        $folder = Split-Path -Parent $shown
        return [pscustomobject]@{ Folder = $folder; Name = (Split-Path -Leaf $folder); Results = $shown; HasResults = $true }
    }
    $f = Get-TesterRunFolders | Select-Object -Last 1
    if (-not $f) { return $null }
    $rj = Join-Path $f.FullName 'results.json'
    return [pscustomobject]@{ Folder = $f.FullName; Name = $f.Name; Results = $rj; HasResults = (Test-Path -LiteralPath $rj) }
}

function Read-TesterResults {
    param([string]$Path)
    $ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $ser.MaxJsonLength = [int]::MaxValue
    return $ser.DeserializeObject([System.IO.File]::ReadAllText($Path))
}
Add-Type -AssemblyName System.Web.Extensions

function Start-TesterRunAndWatch {
    <# Presses F5 (or the Run button by name with -ByButton) and watches the run like a person: the buttons, the status bar, the window
       staying responsive (UI Automation answer time sampled every second), and screenshots at a few moments. Returns the run facts. #>
    param([switch]$ByButton, [switch]$SwitchPages, [switch]$MoveWindow, [int]$TimeoutSec = 900, [string]$Label = 'run')
    $before = @(Get-TesterRunFolders | ForEach-Object { $_.Name })
    $sw = [Diagnostics.Stopwatch]::StartNew()
    if ($ByButton) { [void](Invoke-TesterByName -Name 'Run health check' -Type Button) } else { Send-TesterKeys -Keys '{F5}' -AfterMs 0 }
    $started = $false
    while ($sw.ElapsedMilliseconds -lt 8000) { if (Test-TesterRunning) { $started = $true; break }; Start-Sleep -Milliseconds 100 }
    $startMs = $sw.ElapsedMilliseconds
    $runBtn = Find-TesterElement -Name 'Run health check' -Type Button
    $runOff = $false; try { $runOff = -not $runBtn.Current.IsEnabled } catch { }
    $facts = [pscustomobject]@{ Started = $started; StartMs = $startMs; RunButtonOff = $runOff; CancelOn = $started; Statuses = @(); MaxUiaMs = 0; MaxPingMs = 0; MaxPingAt = ''; UiaSamples = 0
        Moved = $null; MaxUiaAt = ''; Shots = @(); DurationMs = 0; Finished = $false; PeakMB = 0; Folder = ''; LogLines = 0; MidPagesOk = $null }
    $statuses = New-Object System.Collections.ArrayList
    $lastStatus = ''; $nextShot = 3; $did = @{}
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
        # Batch 1: a cheap ping (one round trip to the window's UI thread) apart from the name searches, whose cost grew with the tree (A-1).
        $p0 = [Diagnostics.Stopwatch]::StartNew(); try { $null = $script:TesterState.Window.Current.Name } catch { }; $ping = $p0.ElapsedMilliseconds
        if ($ping -gt [int]$facts.MaxPingMs) { $facts.MaxPingMs = $ping; $facts.MaxPingAt = ("{0:N1}s" -f $sw.Elapsed.TotalSeconds) }
        $t0 = [Diagnostics.Stopwatch]::StartNew()
        $running = Test-TesterRunning
        $st = Get-TesterStatusText
        $lat = $t0.ElapsedMilliseconds
        $facts.UiaSamples++
        if ($lat -gt $facts.MaxUiaMs) { $facts.MaxUiaMs = $lat; $facts.MaxUiaAt = ("{0:N1}s [{1}]" -f $sw.Elapsed.TotalSeconds, $st) }
        try { $script:TesterState.Process.Refresh(); $mb = [int]($script:TesterState.Process.PrivateMemorySize64 / 1MB); if ($mb -gt $facts.PeakMB) { $facts.PeakMB = $mb } } catch { }
        if ($st -and $st -ne $lastStatus) { [void]$statuses.Add(('{0:N1}s {1}' -f $sw.Elapsed.TotalSeconds, $st)); $lastStatus = $st }
        if (-not $running) { break }
        $el = $sw.Elapsed.TotalSeconds
        if ($el -ge $nextShot -and $facts.Shots.Count -lt 4) { $facts.Shots += (Get-TesterScreenText -Label ('{0}-during-{1:N0}s' -f $Label, $el)); $nextShot = $nextShot * 3 }
        if ($MoveWindow -and -not $did.move -and $el -ge 5) {
            $did.move = $true
            try {
                $tp = $script:TesterState.Window.GetCurrentPattern([System.Windows.Automation.TransformPattern]::Pattern)
                $r0 = $script:TesterState.Window.Current.BoundingRectangle
                $tp.Move($r0.X + 60, $r0.Y + 40); Start-Sleep -Milliseconds 600
                $r1 = $script:TesterState.Window.Current.BoundingRectangle
                $tp.Move($r0.X, $r0.Y); Start-Sleep -Milliseconds 400
                $facts.Moved = ([Math]::Abs(($r1.X - $r0.X) - 60) -le 3 -and [Math]::Abs(($r1.Y - $r0.Y) - 40) -le 3); if (-not $facts.Moved) { Write-TesterLog ("Move: from {0},{1} to {2},{3}" -f $r0.X, $r0.Y, $r1.X, $r1.Y) }
            } catch { $facts.Moved = $false; Write-TesterLog "Move failed: $($_.Exception.Message)" }
        }
        if ($SwitchPages -and -not $did.pages -and $el -ge 7) {
            $did.pages = $true
            $ok3 = Show-TesterPage -Number 4
            $facts.Shots += (Get-TesterScreenText -Label "$Label-during-map")
            $ok8 = Show-TesterPage -Number 9
            Start-Sleep -Milliseconds 800
            $log = Get-TesterScreenText -Label "$Label-during-runlog"
            $facts.Shots += $log
            $facts.LogLines = @($log.Lines | Where-Object { $_.Text -match '^\d{1,2}:\d{2}' -or $_.Text -match '\b(INFO|WARN|ERROR|Info|Warning|Error)\b' }).Count
            $facts.MidPagesOk = ((Get-TesterNavPage) -eq 'Run log')
            [void](Show-TesterPage -Number 1)
        }
        Start-Sleep -Milliseconds 700
    }
    $facts.DurationMs = $sw.ElapsedMilliseconds
    $script:TesterState.Shown = ''
    $facts.Finished = -not (Test-TesterRunning)
    $facts.Statuses = $statuses.ToArray()
    $after = @(Get-TesterRunFolders | Where-Object { $before -notcontains $_.Name })
    if ($after) { $facts.Folder = $after[-1].FullName }
    Add-TesterTiming -What "Run duration ($Label, F5 until Cancel turns off)" -Ms $facts.DurationMs
    Add-TesterTiming -What "Run start (F5 until Cancel turns on)" -Ms $facts.StartMs
    Add-TesterTiming -What "Slowest UI Automation answer during the run ($($facts.UiaSamples) samples)" -Ms $facts.MaxUiaMs
    Write-TesterLog ("Run {0}: finished={1} {2} ms, peak private {3} MB, folder {4}" -f $Label, $facts.Finished, $facts.DurationMs, $facts.PeakMB, $facts.Folder)
    return $facts
}

# ======================================================================== step 0: start the window
function Invoke-TesterStep0 {
    Set-TesterStep '0-start'
    $s = Get-TesterScreenText -Label 'start-as-shown'
    $ok = Test-TesterText $s.Text @('Check the health', 'Open an earlier results\.json', 'Environment', 'Standard user|Administrator')
    Add-TesterCheck -Id '0.welcome' -Expect 'Start: Overview with a welcome card (Run health check, Open an earlier results.json), Environment panel with the domain, user badge' -Result $(if ($ok) { 'Pass' } else { 'Fail' }) -Seen ("Nav selection '{0}'. OCR: {1}" -f (Get-TesterNavPage), ($s.Text -replace "`n", ' | ')) -Shot $s.Shot
    if (-not $ok) {
        Send-TesterKeys '^1' -AfterMs 800
        $s2 = Get-TesterScreenText -Label 'start-after-ctrl1'
        $ok2 = Test-TesterText $s2.Text @('Check the health', 'Open an earlier results\.json')
        Add-TesterCheck -Id '0.welcome-after-ctrl1' -Expect 'Welcome card appears once Overview is chosen (diagnosis of 0.welcome)' -Result $(if ($ok2) { 'Info' } else { 'Fail' }) -Seen ('After Ctrl+1: ' + $(if ($ok2) { 'welcome card shown' } else { 'still not shown' })) -Shot $s2.Shot
    }
    $dom = Test-TesterText $s.Text @('Domain', 'Known after a run')
    Add-TesterCheck -Id '0.environment' -Expect 'Environment panel: this computer''s domain, "Known after a run" for the rest' -Result $(if ($dom) { 'Pass' } else { 'Fail' }) -Seen 'Environment panel read by OCR' -Shot $s.Shot
    foreach ($n in @('Run health check', 'Open an earlier results.json')) { [void](Get-TesterControl -Name $n -Type Button -TimeoutSec 1) }
    $badge = Find-TesterElement -Like '*user*' -Type Text
    Add-TesterCheck -Id '0.badge' -Expect 'Badge says standard user or Administrator' -Result $(if ($badge -and $badge.Current.Name -match 'Standard user|Administrator') { 'Pass' } else { 'Fail' }) -Seen ("badge text '{0}'" -f $(if ($badge) { $badge.Current.Name } else { '' }))
}

# ======================================================================== step 1: a first run
function Invoke-TesterStep1 {
    param([string]$Label = 'run1')
    Set-TesterStep '1-first-run'
    Send-TesterKeys '^1' -AfterMs 500
    $f = Start-TesterRunAndWatch -SwitchPages -MoveWindow -Label $Label
    Add-TesterCheck -Id '1.2-buttons' -Expect 'Run button greys out and Cancel turns on' -Result $(if ($f.Started -and $f.RunButtonOff) { 'Pass' } else { 'Fail' }) -Seen ("Cancel on after {0} ms; Run button off: {1}" -f $f.StartMs, $f.RunButtonOff)
    $mapSeen = @($f.Shots | Where-Object { $_.Shot -match 'during-\d' -and (Test-TesterText $_.Text @('CA|Authorit|address|discover')) }).Count -gt 0
    $first = @($f.Shots | Where-Object { $_.Shot -match 'during-\d' } | Select-Object -First 1)
    Add-TesterCheck -Id '1.2-live' -Expect 'Overview shows the run as it happens: a growing map and a progress line' -Result $(if ($mapSeen) { 'Pass' } else { 'Fail' }) -Seen $(if ($first) { 'OCR during the run: ' + (($first[0].Text -split "`n" | Select-Object -Skip 20 -First 25) -join ' | ') } else { 'no screenshot during the run (run too short?)' }) -Shot $(if ($first) { $first[0].Shot } else { '' })
    $named = @($f.Statuses | Where-Object { $_ -match 'https?://|ldap://|\\\\|\.[a-z0-9-]+\.[a-z0-9]+' }).Count
    Add-TesterCheck -Id '1.2-status' -Expect 'Status bar names the current step and address' -Result $(if ($f.Statuses.Count -ge 3 -and $named -gt 0) { 'Pass' } else { 'Fail' }) -Seen ("{0} different status texts, {1} with an address; first: {2}" -f $f.Statuses.Count, $named, (($f.Statuses | Select-Object -First 6) -join ' // '))
    Add-TesterCheck -Id '1.2-responsive' -Expect 'Window can be moved and pages switched while it runs; it never freezes' -Result $(if ($f.Moved -and $f.MidPagesOk -and $f.MaxPingMs -lt 1000) { 'Pass' } else { 'Fail' }) -Seen ("moved by UIA: {0}; page switch to Run log during the run: {1}; slowest window ping {5} ms at {6}; slowest UIA search {2} ms over {3} samples, at {4}" -f $f.Moved, $f.MidPagesOk, $f.MaxUiaMs, $f.UiaSamples, $f.MaxUiaAt, $f.MaxPingMs, $f.MaxPingAt)
    $log = @($f.Shots | Where-Object { $_.Shot -match 'during-runlog' } | Select-Object -First 1)
    Add-TesterCheck -Id '1.3-runlog' -Expect 'Ctrl+9 during the run: the Run log fills with lines' -Result $(if ($f.LogLines -ge 3) { 'Pass' } else { 'Fail' }) -Seen ("{0} log lines read by OCR" -f $f.LogLines) -Shot $(if ($log) { $log[0].Shot } else { '' })
    Add-TesterCheck -Id '1.run-finished' -Expect 'The run finished' -Result $(if ($f.Finished -and $f.Folder) { 'Pass' } else { 'Fail' }) -Seen ("{0:N1} s; folder {1}; peak private memory {2} MB" -f ($f.DurationMs / 1000), (Split-Path -Leaf $f.Folder), $f.PeakMB)
    $script:TesterState | Add-Member -NotePropertyName FirstToast -NotePropertyValue (Get-TesterToasts) -Force
    Start-Sleep -Seconds 1
    Send-TesterKeys '^1' -AfterMs 1200
    $o = Get-TesterScreenText -Label "$Label-overview-done"
    $wr = $script:TesterState.Window.Current.BoundingRectangle
    $lines = @($o.Lines | Sort-Object Y)
    $head = @($lines | Where-Object { $_.Y -gt ($wr.Height * 0.26) -and $_.Y -lt ($wr.Height * 0.40) -and $_.X -gt ($wr.Width * 0.32) -and $_.X -lt ($wr.Width * 0.70) } | ForEach-Object { $_.Text }) -join ' '
    Add-TesterCheck -Id '1.4-headline' -Expect 'A headline sentence at the top says how the PKI is doing' -Result $(if ($head.Length -ge 25 -and $head -notmatch '^\d{2}\s?UTC') { 'Pass' } else { 'Fail' }) -Seen "Headline (OCR): $head" -Shot $o.Shot
    $score = [regex]::Match(($o.Text -replace '\s+', ' '), '\b\d{1,3}\s*out of 100').Value
    $band = [regex]::Match($o.Text, '(?m)^\W*(Healthy|Needs attention|At risk|Critical)\s*$').Groups[1].Value
    $score = "$score, band '$band'"
    Add-TesterCheck -Id '1.4-score' -Expect 'Health score ring (0 to 100) with a band; Partial score when some checks could not run' -Result $(if ((Test-TesterText $o.Text @($script:BandPattern)) -and $o.Text -match '\b\d{1,3}\b') { 'Pass' } else { 'Fail' }) -Seen ("score/band read: '{0}'; Partial score shown: {1}; Held down by: {2}" -f $score, ($o.Text -match 'Partial score'), ($o.Text -match 'Held down by')) -Shot $o.Shot
    $areas = @($script:AreaNames | Where-Object { $o.Text -match [regex]::Escape($_) })
    Add-TesterCheck -Id '1.4-areas' -Expect 'Area bars: CA hierarchy, Revocation, Publication, Enrollment security, Enrollment services, Directory' -Result $(if ($areas.Count -eq 6) { 'Pass' } else { 'Fail' }) -Seen ("found {0}/6: {1}" -f $areas.Count, ($areas -join ', ')) -Shot $o.Shot
    Add-TesterCheck -Id '1.4-next' -Expect 'What to do next: up to three actions with their most probable cause' -Result $(if ($o.Text -match 'What to do next') { 'Pass' } else { 'Fail' }) -Seen (($o.Text -split "`n" | Where-Object { $_ -match 'What to do next' } | Select-Object -First 1)) -Shot $o.Shot
    [void](Move-TesterFocusRegion -Hops 2)
    Send-TesterKeys '{PGDN}' -KeepFocus -AfterMs 800
    $o2 = Get-TesterScreenText -Label "$Label-overview-scrolled"
    Send-TesterKeys '^{HOME}' -KeepFocus -AfterMs 300
    # Since A-1 was fixed the page is in the UIA tree: when Page Down leaves the card's button out of the OCR picture, find it by name.
    $uiaReplay = [bool](Get-TesterControl -Name 'Replay discovery' -TimeoutSec 2)
    $okMap = $o2.Text -match 'Discovery map' -and ($o2.Text -match 'Replay discovery' -or $uiaReplay)
    Add-TesterCheck -Id '1.4-map' -Expect 'The finished map card with Replay discovery (below the fold: Page Down)' -Result $(if ($okMap) { 'Pass' } else { 'Fail' }) -Seen ('After Page Down: ' + (($o2.Text -split "`n" | Where-Object { $_ -match 'Replay|Discovery map|Root CAs|Issuing' }) -join ' | ') + "; Replay discovery in the UIA tree: $uiaReplay") -Shot $o2.Shot
    [void](Get-TesterControl -Name 'Replay discovery' -TimeoutSec 1)
    [void](Get-TesterControl -Name 'How is this scored?' -TimeoutSec 1)
    Send-TesterKeys '{PGUP}' -KeepFocus -AfterMs 200; Send-TesterKeys '{PGUP}' -KeepFocus -AfterMs 200; Send-TesterKeys '{PGUP}' -KeepFocus -AfterMs 400
    # Good means
    if ($f.Folder -and (Test-Path (Join-Path $f.Folder 'results.json'))) {
        $r = Read-TesterResults (Join-Path $f.Folder 'results.json')
        $ie = @($r['Findings'] | Where-Object { $_['StatusCode'] -eq 'INTERNAL_ERROR' })
        Add-TesterCheck -Id '1.good-internal' -Expect 'Nothing is marked Error with INTERNAL_ERROR' -Result $(if ($ie.Count -eq 0) { 'Pass' } else { 'Fail' }) -Seen ("{0} findings, {1} INTERNAL_ERROR, exit code {2}" -f @($r['Findings']).Count, $ie.Count, $r['ExitCode'])
        $cas = @($r['Findings'] | Where-Object { $_['Category'] -match '^CA' -and $_['RelatedCA'] } | ForEach-Object { ($_['RelatedCA'] -replace '\s*\(.*$', '') } | Sort-Object -Unique)
        $exp = Get-TesterExpectation
        $want = $(if ($exp -and $exp.CaCount) { [int]$exp.CaCount } else { 0 })
        Add-TesterCheck -Id '1.good-cas' -Expect 'The list of CAs is the one expected (count from the private expectations file)' -Result $(if ($want -eq 0) { 'Info' } elseif ($cas.Count -eq $want) { 'Pass' } else { 'Fail' }) -Seen ("{0} CAs named in CA findings (expected {1}): {2}" -f $cas.Count, $want, ($cas -join '; '))
    }
    return $f
}

function Invoke-TesterStep1s {
    <# 1.5 How is this scored? Run it LAST in a session: the explanation does not close with Esc (defect), only with a mouse click. #>
    Set-TesterStep '1.5-how-scored'
    Send-TesterKeys '^1' -AfterMs 600
    $p = Invoke-TesterPalette -Query 'How is this scored'
    Start-Sleep -Milliseconds 800
    $h = Get-TesterScreenText -Label 'how-scored'
    Add-TesterCheck -Id '1.5-how-scored' -Expect 'How is this scored? opens a plain-language explanation' -Result $(if ($h.Text -match 'score' -and ($h.Text -match 'weigh|area|point|lower|each|count')) { 'Pass' } else { 'Fail' }) -Seen ('palette picked: ' + $p.Picked + ' | ' + (($h.Text -split "`n" | Where-Object { $_ -match 'score' } | Select-Object -First 4) -join ' | ')) -Shot $h.Shot
    Send-TesterKeys '{ESC}' -AfterMs 500
    $pop = Find-TesterDialog -TimeoutSec 1 -Any
    $popText = $(if ($pop) { Get-TesterTextBlob -Root $pop } else { '' })
    Add-TesterCheck -Id '1.5-esc-closes' -Expect 'Esc closes the "How the score works" explanation (keyboard users)' -Result $(if (-not $pop -or $popText -notmatch 'How the score works') { 'Pass' } else { 'Fail' }) -Seen $(if ($popText) { "still open after Esc: $($popText -replace "`n", ' | ')" } else { 'closed' }) -Shot 'auto'
}

# ======================================================================== step 2: the tour
function Invoke-TesterStep2 {
    Set-TesterStep '2-tour'
    $toast = $(if ($script:TesterState.PSObject.Properties["FirstToast"]) { $script:TesterState.FirstToast + " (read right after the run)" } else { Get-TesterToasts })
    $offered = $toast -match 'tour'
    Add-TesterCheck -Id '2.1-offered' -Expect 'After the first run a notice at the bottom right offers a short tour' -Result $(if ($offered) { 'Pass' } else { 'Fail' }) -Seen ("toast text: " + ($toast -replace "`n", ' | ')) -Shot 'auto'
    $p = Invoke-TesterPalette -Query 'tour'
    Start-Sleep -Milliseconds 800
    $stops = @()
    for ($i = 1; $i -le 5; $i++) {
        $title = Find-TesterById -Id 'TxtTourTitle'; $stepT = Find-TesterById -Id 'TxtTourStep'; $text = Find-TesterById -Id 'TxtTourText'
        $t = '{0} | {1} | {2}' -f $(if ($stepT) { $stepT.Current.Name }), $(if ($title) { $title.Current.Name }), $(if ($text) { $text.Current.Name })
        $shot = Save-TesterShot -Label "tour-stop$i"
        $stops += [pscustomobject]@{ N = $i; Text = $t; Shot = $shot }
        if ($i -lt 5) { $ok = Invoke-TesterByName -Name 'Next stop' -Type Button; Start-Sleep -Milliseconds 600 }
    }
    $distinct = @($stops | ForEach-Object { $_.Text } | Sort-Object -Unique).Count
    Add-TesterCheck -Id '2.2-stops' -Expect 'Five stops, each pointing at one part of the window (score, What to do next, the map, CAs and templates, Ctrl+K and Explain)' -Result $(if ($distinct -eq 5) { 'Pass' } else { 'Fail' }) -Seen (($stops | ForEach-Object { "[$($_.N)] $($_.Text)" }) -join ' // ') -Shot $stops[1].Shot
    [void](Invoke-TesterByName -Name 'Previous stop' -Type Button); Start-Sleep -Milliseconds 500
    $back = (Find-TesterById -Id 'TxtTourStep').Current.Name
    Send-TesterKeys '{ENTER}' -KeepFocus -AfterMs 500
    $afterEnter = (Find-TesterById -Id 'TxtTourStep').Current.Name
    Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 600
    $skip = Find-TesterById -Id 'BtnTourSkip'
    $closed = $(if ($skip) { $skip.Current.IsOffscreen } else { $true })
    Add-TesterCheck -Id '2.2-keys' -Expect 'Next, Back and Close the tour work with the mouse and with Enter / Esc' -Result $(if ($back -ne $stops[4].Text -and $closed) { 'Pass' } else { 'Fail' }) -Seen ("after Back: '{0}'; after Enter: '{1}'; closed by Esc: {2}" -f $back, $afterEnter, $closed) -Shot 'auto'
}
