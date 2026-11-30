# Tester steps for GUI-1 (developer only): the "CAs and templates" page and the shortcut scheme, driven in the REAL window from outside its
# process, with the keyboard only, and read with UI Automation (no OCR needed: page content is in the automation tree).
# Run on an opened results file, for example the estate sample (generic names):
#   powershell.exe -NoProfile -STA -File tools\dev\tester\Invoke-MspkiTesterRound.ps1 -Steps PKI,KEYS -OpenResults out\estate-sample\estate\results.json

function Get-TesterAncestorId {
    <# The automation ids of the focused element and its ancestors, nearest first (to say which control holds the keyboard focus). #>
    $ids = New-Object System.Collections.Generic.List[string]
    $f = $null; try { $f = $script:AE::FocusedElement } catch { }
    $w = [System.Windows.Automation.TreeWalker]::RawViewWalker
    for ($i = 0; $i -lt 40 -and $null -ne $f; $i++) {
        try { if ($f.Current.ProcessId -ne $script:TesterState.Process.Id) { break }; if ($f.Current.AutomationId) { $ids.Add([string]$f.Current.AutomationId) }; $f = $w.GetParent($f) } catch { break }
    }
    return , $ids.ToArray()
}

function Test-TesterFocusIn { param([string]$Id) $ids = Get-TesterAncestorId; return ($ids -contains $Id) }

function Get-TesterPaneTitle { return (Get-TesterIdName -Id 'PkiPaneTitle') }

function Test-TesterFocusInPane {
    <# True when the keyboard focus is in the page but in none of its lists, grids or boxes: that is, in the details pane (whose host has no automation peer). #>
    $ids = Get-TesterAncestorId
    if ($ids.Count -eq 0) { return $false }
    return (@($ids | Where-Object { $_ -in @('NavList', 'PkiHierList', 'PkiGrid', 'PkiIssuedGrid', 'FltPki', 'FltPkiIssued', 'PaletteList', 'PaletteText') }).Count -eq 0 -and $ids -contains 'Tabs')
}

function Move-TesterFocusTo {
    <# F6 (the region key) until the keyboard focus is inside the control with this automation id. Returns how many presses it took, or -1. #>
    param([Parameter(Mandatory = $true)][string]$Id, [int]$Max = 8)
    for ($i = 0; $i -le $Max; $i++) {
        if (Test-TesterFocusIn -Id $Id) { return $i }
        Send-TesterKeys '{F6}' -KeepFocus -AfterMs 300
    }
    return -1
}

function Get-TesterIdText {
    <# What UI Automation reads under the control with this automation id (names of its descendants, on screen only). #>
    param([Parameter(Mandatory = $true)][string]$Id, [int]$Max = 400)
    $e = Find-TesterById -Id $Id
    if (-not $e) { return '' }
    return ((Get-TesterTexts -Root $e -Max $Max) -join "`n")
}

function Get-TesterIdName { param([string]$Id) $e = Find-TesterById -Id $Id; if ($e) { return [string]$e.Current.Name }; return '' }

function Get-TesterNavSelected {
    $nav = Find-TesterById -Id 'NavList'
    if (-not $nav) { return '' }
    foreach ($i in @(Find-TesterAll -Root $nav -Type ListItem)) {
        try { $p = $i.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern); if ($p.Current.IsSelected) { return [string]$i.Current.Name } } catch { }
    }
    return ''
}

# ======================================================================== the page, keyboard only
function Invoke-TesterStepPKI {
    Set-TesterStep 'pki-page'
    Send-TesterKeys '^1' -AfterMs 600
    Send-TesterKeys '^3' -AfterMs 1500
    $nav = Get-TesterNavSelected
    $list = Find-TesterById -Id 'PkiHierList'
    Add-TesterCheck -Id 'P.1-open' -Expect 'Ctrl+3 opens "CAs and templates" (third in the navigation pane) on the Hierarchy view' -Result $(if ($nav -eq 'CAs and templates' -and $list -and -not $list.Current.IsOffscreen) { 'Pass' } else { 'Fail' }) -Seen ("navigation selected: '{0}'; hierarchy list on screen: {1}" -f $nav, [bool]($list -and -not $list.Current.IsOffscreen)) -Shot 'auto'

    $hier = Get-TesterIdText -Id 'PkiHierList'
    $rows = @($hier -split "`n" | Where-Object { $_ -match ', (Enterprise|Offline|Standalone)' })
    $summary = Get-TesterIdName -Id 'TxtPkiHierSummary'
    Add-TesterCheck -Id 'P.2-uia-hierarchy' -Expect 'UI Automation reads the hierarchy: one row per CA with its type, validity and CRL state, and the summary line' -Result $(if ($rows.Count -ge 2 -and $summary -match 'hierarch') { 'Pass' } else { 'Fail' }) -Seen ("summary: '{0}'; rows read: {1}; first: '{2}'" -f $summary, $rows.Count, $(if ($rows.Count) { $rows[0] } else { '' })) -Shot 'auto'
    $off = @($rows | Where-Object { $_ -match ', Offline root CA' })
    Add-TesterCheck -Id 'P.2-offline-root' -Expect 'An offline root is read as "expected to be off", never as a fault' -Result $(if ($off.Count -eq 0) { 'Info' } elseif (@($off | Where-Object { $_ -match '(?i)expected to be off' -and $_ -notmatch '(?i)fail|critical|error' }).Count -eq $off.Count) { 'Pass' } else { 'Fail' }) -Seen ($(if ($off.Count) { $off -join ' || ' } else { 'this run has no offline root' })) -Shot 'auto'

    $hops = Move-TesterFocusTo -Id 'PkiHierList'
    $pane0 = Get-TesterPaneTitle
    Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 600
    $pane1 = Get-TesterPaneTitle
    Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 600
    $pane2 = Get-TesterPaneTitle
    Add-TesterCheck -Id 'P.3-keyboard-hierarchy' -Expect 'F6 reaches the hierarchy; Down moves from CA to CA and the details pane follows' -Result $(if ($hops -ge 0 -and $pane1 -and ($pane1 -ne $pane0 -or $pane2 -ne $pane1)) { 'Pass' } else { 'Fail' }) -Seen ("F6 presses: {0}; pane after Down: '{1}'; after Down again: '{2}'" -f $hops, (($pane1 -split "`n" | Select-Object -First 3) -join ' / '), (($pane2 -split "`n" | Select-Object -First 3) -join ' / ')) -Shot 'auto'
    Send-TesterKeys '{ENTER}' -KeepFocus -AfterMs 500
    $inPane = Test-TesterFocusInPane
    Add-TesterCheck -Id 'P.3-enter-pane' -Expect 'Enter moves the keyboard into the details pane of the selected CA' -Result $(if ($inPane) { 'Pass' } else { 'Fail' }) -Seen ("focus chain: {0}" -f ((Get-TesterAncestorId | Select-Object -First 6) -join ' < ')) -Shot 'auto'

    # Templates: the matrix
    [void](Invoke-TesterPalette -Query 'Show which CA publishes which template'); Start-Sleep -Milliseconds 900
    $grid = Find-TesterById -Id 'PkiGrid'
    $showing0 = Get-TesterIdName -Id 'TxtPkiTplShowing'
    $cells = Get-TesterIdText -Id 'PkiGrid' -Max 300
    $words = @('Published', 'AD says so', 'AD only', 'CA only') | Where-Object { $cells -match [regex]::Escape($_) }
    Add-TesterCheck -Id 'P.4-matrix' -Expect 'The palette opens the Templates view; UI Automation reads the cells as words (published / AD says so / disagree), not only colour' -Result $(if ($grid -and -not $grid.Current.IsOffscreen -and @($words).Count -ge 1 -and $showing0) { 'Pass' } else { 'Fail' }) -Seen ("'{0}'; cell words read: {1}" -f $showing0, (@($words) -join ', ')) -Shot 'auto'
    Send-TesterKeys '^f' -AfterMs 400
    $inSearch = Test-TesterFocusIn -Id 'FltPki'
    [System.Windows.Forms.SendKeys]::SendWait('zzqq-no-such-template'); Start-Sleep -Milliseconds 900
    $showingNo = Get-TesterIdName -Id 'TxtPkiTplShowing'
    $emptyText = Get-TesterIdName -Id 'TxtPkiTplEmpty'
    Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 800
    $showing1 = Get-TesterIdName -Id 'TxtPkiTplShowing'
    Add-TesterCheck -Id 'P.5-search' -Expect 'Ctrl+F goes to the search box; a search with no match says so; Esc clears it' -Result $(if ($inSearch -and $showingNo -ne $showing0 -and $showing1 -eq $showing0) { 'Pass' } else { 'Fail' }) -Seen ("in the search box: {0}; before '{1}'; no match '{2}' / '{3}'; after Esc '{4}'" -f $inSearch, $showing0, $showingNo, $emptyText, $showing1) -Shot 'auto'
    $hopsG = Move-TesterFocusTo -Id 'PkiGrid'
    Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 500
    $t1 = Get-TesterPaneTitle
    Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 500; Send-TesterKeys '{RIGHT}' -KeepFocus -AfterMs 300; Send-TesterKeys '{RIGHT}' -KeepFocus -AfterMs 500
    $t2 = Get-TesterPaneTitle
    $stillGrid = Test-TesterFocusIn -Id 'PkiGrid'
    Add-TesterCheck -Id 'P.6-keyboard-matrix' -Expect 'F6 reaches the matrix; the arrow keys move by row and by column; the details pane shows the template' -Result $(if ($hopsG -ge 0 -and $stillGrid -and $t1 -and $t2 -ne $t1) { 'Pass' } else { 'Fail' }) -Seen ("F6 presses: {0}; focus still in the grid after Right: {1}; pane: '{2}' then '{3}'" -f $hopsG, $stillGrid, (($t1 -split "`n" | Select-Object -First 2) -join ' / '), (($t2 -split "`n" | Select-Object -First 2) -join ' / ')) -Shot 'auto'

    # Issued certificates: rows, or exactly why there are none
    [void](Invoke-TesterPalette -Query 'Show the issued certificates'); Start-Sleep -Milliseconds 2500
    $ig = Find-TesterById -Id 'PkiIssuedGrid'
    $state = Get-TesterIdName -Id 'TxtPkiIssuedTitle'
    $showingI = Get-TesterIdName -Id 'TxtPkiIssuedShowing'
    $tiles = Get-TesterIdText -Id 'PkiTileList' -Max 40
    $hasRows = ($ig -and -not $ig.Current.IsOffscreen -and $showingI -match '\d')
    $hasState = ($state -and $state.Length -gt 8)
    Add-TesterCheck -Id 'P.7-issued' -Expect 'Issued certificates: the counts and the table, or a plain statement of why there are no rows (not requested / component not present / permission denied)' -Result $(if ($hasRows -or $hasState) { 'Pass' } else { 'Fail' }) -Seen ($(if ($hasRows) { "table: '{0}'; tiles: {1}" -f $showingI, (($tiles -split "`n" | Select-Object -First 8) -join ' / ') } else { "state: '{0}' / '{1}'" -f $state, (Get-TesterIdName -Id 'TxtPkiIssuedText') })) -Shot 'auto'
    if ($hasRows) {
        $hopsI = Move-TesterFocusTo -Id 'PkiIssuedGrid'
        Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 500; Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 600
        $sumTitle = $tiles; $rowPane = Get-TesterPaneTitle
        Add-TesterCheck -Id 'P.7-issued-keyboard' -Expect 'F6 reaches the table; Down selects a certificate and the details pane shows it' -Result $(if ($hopsI -ge 0 -and $rowPane) { 'Pass' } else { 'Fail' }) -Seen ("F6 presses: {0}; pane: '{1}'" -f $hopsI, (($rowPane -split "`n" | Select-Object -First 4) -join ' / ')) -Shot 'auto'
    }
    Send-TesterKeys '^1' -AfterMs 600
}

# ======================================================================== shortcuts follow the navigation pane
function Invoke-TesterStepKEYS {
    Set-TesterStep 'page-shortcuts'
    $want = @('Overview', 'Findings', 'CAs and templates', 'Discovery map', 'Timeline', 'Objects', 'PKI services', 'History', 'Run log')
    $seen = New-Object System.Collections.Generic.List[string]
    $bad = 0
    for ($i = 1; $i -le 9; $i++) {
        Send-TesterKeys ('^{0}' -f $i) -AfterMs 900
        $n = Get-TesterNavSelected
        $seen.Add(('{0}={1}' -f $i, $n)); if ($n -ne $want[$i - 1]) { $bad++ }
    }
    Add-TesterCheck -Id 'K.1-ctrl-digits' -Expect 'Ctrl+1 to Ctrl+9 open the pages in the order of the navigation pane' -Result $(if ($bad -eq 0) { 'Pass' } else { 'Fail' }) -Seen ($seen -join ', ') -Shot 'auto'
    Send-TesterKeys '{F1}' -AfterMs 900
    $learn = Get-TesterNavSelected
    Add-TesterCheck -Id 'K.2-f1' -Expect 'F1 opens the Learn page' -Result $(if ($learn -eq 'Learn') { 'Pass' } else { 'Fail' }) -Seen ("navigation selected: '{0}'" -f $learn) -Shot 'auto'
    $tips = @()
    $navEl = Find-TesterById -Id 'NavList'
    if ($navEl) { $tips = @(Find-TesterAll -Root $navEl -Type ListItem | ForEach-Object { [string]$_.Current.Name }) }
    Add-TesterCheck -Id 'K.3-nav-names' -Expect 'Every navigation item has an accessible name, ten pages in all' -Result $(if ($tips.Count -eq 10 -and @($tips | Where-Object { -not $_ }).Count -eq 0) { 'Pass' } else { 'Fail' }) -Seen ($tips -join ', ') -Shot 'auto'
    Send-TesterKeys '^1' -AfterMs 600
}
