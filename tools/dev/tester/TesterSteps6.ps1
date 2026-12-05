# Tester steps for FINISH-1 Part D3 (developer only): the fix-script jobs and one job on each new view, driven in the REAL window from
# outside its process, with the keyboard only, and read with UI Automation.
#   FIXJOBS  for each "Fix script: ..." entry of the command palette: find it, open it, read the cause first, confirm the retirement
#            in words where the script removes something, copy, save; the clipboard and the saved file must equal the text the
#            catalog gives for that finding (its header plus the script, unchanged).
#   RETIRE   "Can <CA> be retired?": the verdict, what blocks and what could not be checked, in words.
#   ADDR     "Which published address fails?": the Addresses view filtered from the palette, a row, its pane, the address copied.
# Run on an opened results file whose folder lies under out\ (Save writes into that folder), for example a copy of the estate sample:
#   powershell.exe -NoProfile -STA -File tools\dev\tester\Invoke-MspkiTesterRound.ps1 -Steps FIXJOBS,RETIRE,ADDR -OpenResults out\<folder>\results.json -Evidence out\<evidence>
# The harness never runs a script text: it compares text with text.

function Move-TesterTabTo {
    <# Tab until the focused element's name is like -Like. Returns the number of Tab presses, or -1 (the focus is left where it ended). #>
    param([Parameter(Mandatory = $true)][string]$Like, [int]$Max = 40, [switch]$Back)
    for ($i = 0; $i -le $Max; $i++) {
        $n = ''
        try { $n = [string]$script:AE::FocusedElement.Current.Name } catch { $n = '' }
        if ($n -like $Like) { return $i }
        Send-TesterKeys $(if ($Back) { '+{TAB}' } else { '{TAB}' }) -KeepFocus -AfterMs 120
    }
    return -1
}

function Get-TesterNormalText {
    <# Text for a comparison of two copies of the same script: line ends as LF, no byte order mark, no line end at the very end. #>
    param([AllowNull()][string]$Text)
    if ($null -eq $Text) { return '' }
    return (($Text.TrimStart([char]0xFEFF) -replace "`r`n", "`n") -replace "`r", "`n").TrimEnd("`n")
}

function Get-TesterFixExpectation {
    <# What the catalog gives for every finding of the results file on show that is offered a script: { FindingId; EntryId; Title;
       IsRemoval; Text (header plus script); Script (the catalog's script text alone) }. Computed with the product's own model code in
       this (the tester's) process; nothing is run. #>
    $path = [string]$script:TesterState.Shown
    if (-not $path -or -not (Test-Path -LiteralPath $path)) { return @() }
    if ($null -eq (Get-Module MspkiHealthCheck)) { Import-Module (Join-Path $script:TesterState.Repo 'src\MspkiHealthCheck.psd1') -Force }
    $doc = & (Get-Module MspkiHealthCheck) { param($p) ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8)) } $path
    $catalog = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog })
    $out = New-Object System.Collections.ArrayList
    foreach ($f in @($doc.Findings | Where-Object { $null -ne $_ })) {
        foreach ($v in @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptView -Finding $x } $f)) {
            if ($null -eq $v) { continue }
            $entry = @($catalog | Where-Object { [string]$_.Id -eq [string]$v.Id })[0]
            [void]$out.Add([pscustomobject]@{ FindingId = [string]$f.Id; EntryId = [string]$v.Id; Title = [string]$v.Title; IsRemoval = [bool]$v.IsRemoval; Text = [string]$v.CopyScript; Script = [string]$entry.Script; FileName = [string]$v.FileName })
        }
    }
    return $out.ToArray()
}

function Get-TesterElementValue {
    param([string]$Id)
    $e = Find-TesterById -Id $Id
    if (-not $e) { return $null }
    try { return [string]$e.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value } catch { return [string]$e.Current.Name }
}

function Test-TesterEnabled { param([string]$Id) $e = Find-TesterById -Id $Id; if (-not $e) { return $false }; try { return [bool]$e.Current.IsEnabled } catch { return $false } }

# ======================================================================== the fix-script jobs
function Invoke-TesterStepFIXJOBS {
    Set-TesterStep 'fix-jobs'
    $expect = @(Get-TesterFixExpectation)
    Add-TesterCheck -Id 'F.0-offers' -Expect 'The results file on show has at least one finding with a fix script for a confirmed cause' -Result $(if ($expect.Count -gt 0) { 'Pass' } else { 'Info' }) -Seen ('{0} offer(s): {1}' -f $expect.Count, (@($expect | ForEach-Object { '{0} {1}{2}' -f $_.FindingId, $_.EntryId, $(if ($_.IsRemoval) { ' (removal)' } else { '' }) }) -join ', '))
    $several = @($expect | Group-Object FindingId | Where-Object { $_.Count -gt 1 })
    Add-TesterCheck -Id 'F.0-choose' -Expect 'A finding with more than one fitting script lists them, each naming the cause it repairs; the user chooses' -Result 'Info' -Seen $(if ($several.Count -gt 0) { '{0} finding(s) with several scripts' -f $several.Count } else { 'no finding of this file is offered more than one script (no two offerable catalog entries repair the same cause); the list is covered by the window tests' })
    Send-TesterKeys '^1' -AfterMs 600

    # Find: the palette lists the fix scripts by name (a row is read as "<kind>: <title>").
    $p = Invoke-TesterPalette -Query 'fix script' -NoEnter
    $fixItems = @($p.Items | Where-Object { $_ -like '*Fix script:*' })
    Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 400
    Add-TesterCheck -Id 'F.1-find' -Expect 'Ctrl+K, "fix script": every offered script is listed by name, first' -Result $(if ($fixItems.Count -ge [Math]::Min(1, $expect.Count) -and $fixItems.Count -eq @($expect | Select-Object -ExpandProperty FindingId -Unique).Count) { 'Pass' } else { 'Fail' }) -Seen ('{0} entries: {1}' -f $fixItems.Count, ($fixItems -join ' || ')) -Shot 'auto'

    for ($n = 0; $n -lt $fixItems.Count; $n++) {
        $tag = 'F.{0}' -f ($n + 2)
        $keys = 0
        $index = [Array]::IndexOf([string[]]@($p.Items), [string]$fixItems[$n])
        [void](Invoke-TesterPalette -Query 'fix script' -Down $index); Start-Sleep -Milliseconds 1200
        $keys += 2 + 10 + $index + 1   # Ctrl+K, the ten letters, Down, Enter
        $title = Get-TesterIdName -Id 'FixSheetTitle'
        # The sheet's scrolling part holds the cause, the confirmation and the script; its buttons sit below it (the window is the root).
        $card = $null; $scroll = Find-TesterById -Id 'FixScroll'
        $blob = $(if ($scroll) { (Get-TesterTexts -Root $scroll -Max 600) -join "`n" } else { '' })
        # Two findings may be offered the same catalog entry: the sheet names its finding ("For finding <id>: ..."), and that decides.
        $forId = ''; foreach ($t in @(Get-TesterTexts -Max 6000)) { if ([string]$t -match '^For finding (\S+?):') { $forId = $Matches[1]; break } }
        $want = @($expect | Where-Object { $_.Title -eq $title -and (-not $forId -or $_.FindingId -eq $forId) })[0]
        $causeAt = $blob.IndexOf('The cause this script repairs'); $scriptAt = $blob.IndexOf('Command line to run the script')
        Add-TesterCheck -Id "$tag-open" -Expect 'Enter opens the fix-script screen; UI Automation reads its title, and the cause it repairs and what the run confirmed come before anything else' -Result $(if ($title -and $want -and $causeAt -ge 0 -and $blob -match 'Confirmed by this run') { 'Pass' } else { 'Fail' }) -Seen ("title: '{0}'; in the catalog for this file: {1}; 'The cause this script repairs' read: {2}; 'Confirmed by this run' read: {3}" -f $title, [bool]$want, ($causeAt -ge 0), ($blob -match 'Confirmed by this run')) -Shot 'auto'
        if (-not $want) { Send-TesterKeys '{ESC}' -AfterMs 500; continue }
        $causeBox = Find-TesterElement -Name 'The cause this script repairs' -Type Edit -Root $card
        $evidBox = Find-TesterElement -Name 'Confirmed by this run' -Type Edit -Root $card
        $causeText = $(if ($causeBox) { try { [string]$causeBox.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value } catch { '' } } else { '' })
        $evidText = $(if ($evidBox) { try { [string]$evidBox.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value } catch { '' } } else { '' })
        Add-TesterCheck -Id "$tag-cause" -Expect 'The cause and the evidence are plain sentences a screen reader is given (not a code)' -Result $(if ($causeText.Length -gt 15 -and $evidText.Length -gt 15 -and $causeText -notmatch '^[A-Z_0-9-]+$') { 'Pass' } else { 'Fail' }) -Seen ("cause: '{0}' | confirmed: '{1}'" -f $causeText, $evidText)

        if ($want.IsRemoval) {
            # Confirm the retirement in words: until then there is nothing to copy.
            $scriptBefore = Get-TesterElementValue -Id 'TxtFixScript'
            $copyBefore = Test-TesterEnabled -Id 'BtnFixCopy'; $saveBefore = Test-TesterEnabled -Id 'BtnFixSave'
            $locked = (-not $copyBefore -and -not $saveBefore -and ([string]$scriptBefore).IndexOf($want.Script.Substring(0, [Math]::Min(60, $want.Script.Length))) -lt 0)
            Add-TesterCheck -Id "$tag-locked" -Expect 'A removal script: "confirm that ... is retired" is read, naming what is retired; Copy and Save are off and the screen holds no script text until the name is typed' -Result $(if ($blob -match 'Removal script: confirm that .+ is retired' -and $locked) { 'Pass' } else { 'Fail' }) -Seen ("prompt read: {0}; Copy enabled: {1}; Save enabled: {2}; script text on the screen: {3}" -f $(if ($blob -match '(Removal script: confirm that .+ is retired)') { $Matches[1] } else { 'no' }), $copyBefore, $saveBefore, $(if ($scriptBefore) { 'yes ({0} characters)' -f ([string]$scriptBefore).Length } else { 'none' })) -Shot 'auto'
            $tabs = Move-TesterTabTo -Like 'Name of the CA*'
            $boxName = ''; try { $boxName = [string]$script:AE::FocusedElement.Current.Name } catch { }
            $caName = $(if ($boxName -match 'Type (.+?) to confirm that .+ is retired\.$') { $Matches[1] } else { '' })
            [System.Windows.Forms.SendKeys]::SendWait('not the name'); Start-Sleep -Milliseconds 700
            $stateWrong = Get-TesterIdName -Id 'TxtFixConfirmState'
            $copyWrong = Test-TesterEnabled -Id 'BtnFixCopy'
            [System.Windows.Forms.SendKeys]::SendWait('^a'); [System.Windows.Forms.SendKeys]::SendWait('{DEL}')
            [System.Windows.Forms.SendKeys]::SendWait(($caName -replace '([+^%~(){}\[\]])', '{$1}')); Start-Sleep -Milliseconds 900
            $stateRight = Get-TesterIdName -Id 'TxtFixConfirmState'
            $copyRight = Test-TesterEnabled -Id 'BtnFixCopy'
            $keys += [Math]::Max(0, $tabs) + 12 + 2 + $caName.Length
            Add-TesterCheck -Id "$tag-confirm" -Expect 'Tab reaches the box, whose name says what to type; another text keeps the screen locked and says so; the name of the CA unlocks Copy and Save, and the screen says so' -Result $(if ($tabs -ge 0 -and $caName -and -not $copyWrong -and $copyRight -and $stateWrong -and $stateRight -and $stateWrong -ne $stateRight) { 'Pass' } else { 'Fail' }) -Seen ("Tab presses: {0}; box: '{1}'; after another text: '{2}' (Copy enabled {3}); after the name: '{4}' (Copy enabled {5})" -f $tabs, $boxName, $stateWrong, $copyWrong, $stateRight, $copyRight) -Shot 'auto'
        }

        # Copy.
        Set-TesterClipboard -Text 'tester: nothing copied yet'
        $tabsCopy = Move-TesterTabTo -Like 'Copy the fix script'
        if ($tabsCopy -lt 0) { $tabsCopy = Move-TesterTabTo -Like 'Copy the fix script' -Back }
        Send-TesterKeys ' ' -KeepFocus -AfterMs 900
        $keys += [Math]::Max(0, $tabsCopy) + 1
        $status = Get-TesterIdName -Id 'TxtFixStatus'
        $clip = Get-TesterNormalText (Get-TesterClipboard)
        # Several findings may be offered the same catalog entry (one title): the clipboard must equal the text for exactly one of them,
        # and the saved file must then carry that finding's id in its name.
        $hit = @($expect | Where-Object { $_.Title -eq $title -and (Get-TesterNormalText $_.Text) -ceq $clip })
        if ($hit.Count -eq 1) { $want = $hit[0] }
        $wantText = Get-TesterNormalText $want.Text
        $wantScript = Get-TesterNormalText $want.Script
        $head = $(if ($clip.Length -ge $wantScript.Length) { $clip.Substring(0, $clip.Length - $wantScript.Length) } else { '' })
        $headLines = @($head -split "`n" | Where-Object { $_.Trim() })
        $headOk = ($headLines.Count -ge 5 -and @($headLines | Where-Object { -not $_.StartsWith('#') }).Count -eq 0 -and $head -match '# Repairs this cause:' -and $head -match '# Confirmed by this run:')
        Add-TesterCheck -Id "$tag-copy" -Expect 'Tab to "Copy the fix script", Space: the screen says it was copied; the clipboard is the header (comment lines that name the finding, the cause and what the run confirmed) followed by the catalog''s script text, unchanged' -Result $(if ($tabsCopy -ge 0 -and $status -like 'Copied the script*' -and $clip -ceq $wantText -and $clip.EndsWith($wantScript, [StringComparison]::Ordinal) -and $headOk) { 'Pass' } else { 'Fail' }) -Seen ("Tab presses: {0}; said: '{1}'; clipboard {2} characters, expected {3}, equal: {4}; ends with the catalog script ({5} characters): {6}; header lines: {7}, all comments: {8}" -f $tabsCopy, $status, $clip.Length, $wantText.Length, ($clip -ceq $wantText), $wantScript.Length, $clip.EndsWith($wantScript, [StringComparison]::Ordinal), $headLines.Count, $headOk) -Shot 'auto'

        # Save.
        $folder = Join-Path (Split-Path -Parent ([string]$script:TesterState.Shown)) 'fix-scripts'
        $before = @(Get-ChildItem -LiteralPath $folder -Filter '*.ps1' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        $tabsSave = Move-TesterTabTo -Like 'Save the fix script as a file in the run folder'
        if ($tabsSave -lt 0) { $tabsSave = Move-TesterTabTo -Like 'Save the fix script as a file in the run folder' -Back }
        Send-TesterKeys ' ' -KeepFocus -AfterMs 1200
        $keys += [Math]::Max(0, $tabsSave) + 1
        $statusSave = Get-TesterIdName -Id 'TxtFixStatus'
        $new = @(Get-ChildItem -LiteralPath $folder -Filter '*.ps1' -ErrorAction SilentlyContinue | Where-Object { $before -notcontains $_.FullName })
        $fileText = $(if ($new.Count -eq 1) { Get-TesterNormalText ([System.IO.File]::ReadAllText($new[0].FullName, [System.Text.Encoding]::UTF8)) } else { '' })
        Add-TesterCheck -Id "$tag-save" -Expect 'Tab to "Save the fix script", Space: one new file in the run folder (fix-scripts); the screen names it and says it was not opened and not run; the file equals the clipboard text' -Result $(if ($tabsSave -ge 0 -and $new.Count -eq 1 -and $statusSave -like 'Saved to *It was not opened and not run.*' -and $fileText -ceq $wantText -and (-not $want.FileName -or $new[0].Name -eq $want.FileName)) { 'Pass' } else { 'Fail' }) -Seen ("Tab presses: {0}; new files: {1} ({2}); said: '{3}'; file equals the expected text: {4}" -f $tabsSave, $new.Count, $(if ($new.Count -eq 1) { $new[0].Name } else { '' }), ($statusSave -replace [regex]::Escape((Split-Path -Parent ([string]$script:TesterState.Shown))), '<run folder>'), ($fileText -ceq $wantText)) -Shot 'auto'
        Add-TesterTiming -What ('Fix-script job {0} ({1}): key presses from Ctrl+K to the saved file' -f ($n + 1), $(if ($want.IsRemoval) { 'removal' } else { 'repair' })) -Ms $keys
        Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 600
        $closed = $true; $c2 = Find-TesterById -Id 'BtnFixCopy'; if ($c2) { try { $closed = [bool]$c2.Current.IsOffscreen } catch { $closed = $true } }
        Add-TesterCheck -Id "$tag-esc" -Expect 'Esc closes the fix-script screen' -Result $(if ($closed) { 'Pass' } else { 'Fail' }) -Seen ("screen gone: {0}; focus: {1}" -f $closed, (Get-TesterFocusName))
    }
    Send-TesterKeys '^1' -AfterMs 600
}

# ======================================================================== "Can I retire this CA?"
function Invoke-TesterStepRETIRE {
    Set-TesterStep 'retire-job'
    Send-TesterKeys '^1' -AfterMs 600
    $p = Invoke-TesterPalette -Query 'be retired' -NoEnter
    $items = @($p.Items | Where-Object { $_ -like '*Can * be retired?*' })
    Add-TesterCheck -Id 'R.1-find' -Expect 'Ctrl+K, "be retired": one entry per CA, "Can <CA> be retired?"' -Result $(if ($items.Count -ge 1) { 'Pass' } else { 'Fail' }) -Seen ('{0} entries' -f $items.Count) -Shot 'auto'
    if ($items.Count -eq 0) { Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 400; return }
    [System.Windows.Forms.SendKeys]::SendWait('{ENTER}'); Start-Sleep -Milliseconds 2000
    $nav = Get-TesterNavSelected
    $title = Get-TesterPaneTitle
    $all = @(Get-TesterTexts -Max 1500)
    $from = [Array]::IndexOf([string[]]$all, [string]$title)
    $pane = @($(if ($from -ge 0) { $all[$from..($all.Count - 1)] } else { $all }))
    $verdict = @($pane | Where-Object { $_ -match '^(Not ready to retire|Nothing found that blocks|Ready to retire|Not worked out|Not asked)' -or $_ -match '(?i)\bretire' } | Select-Object -First 3)
    $blocks = @($pane | Where-Object { $_ -match '\(blocks retirement\)' })
    $gaps = @($pane | Where-Object { $_ -match '^What could not be checked' -or $_ -match 'not checked' })
    Add-TesterCheck -Id 'R.2-answer' -Expect 'Enter opens "CAs and templates" with the readiness view in the details pane; UI Automation reads the question as the title and a verdict in words' -Result $(if ($nav -eq 'CAs and templates' -and $title -like 'Can * be retired?' -and $verdict.Count -ge 1) { 'Pass' } else { 'Fail' }) -Seen ("page: '{0}'; title is the question: {1}; verdict lines read: {2}; sections that block: {3}; 'not checked' lines: {4}" -f $nav, ($title -like 'Can * be retired?'), $verdict.Count, $blocks.Count, $gaps.Count) -Shot 'auto'
    $never = @($pane | Where-Object { $_ -cmatch '^-[A-Z][A-Za-z]+$|\bDecommissionCA\b|_[A-Z]{3,}' })
    Add-TesterCheck -Id 'R.3-plain' -Expect 'Nothing in the view is a parameter name or a status code' -Result $(if ($never.Count -eq 0) { 'Pass' } else { 'Fail' }) -Seen ('{0} such text(s)' -f $never.Count)
    Send-TesterKeys '%{LEFT}' -AfterMs 900
    $back = Get-TesterPaneTitle
    Add-TesterCheck -Id 'R.4-back' -Expect 'Alt+Left goes back to the CA' -Result $(if ($back -and $back -notlike 'Can * be retired?') { 'Pass' } else { 'Fail' }) -Seen ("title is the question after Alt+Left: {0}" -f ($back -like 'Can * be retired?'))
    Add-TesterTiming -What 'Retire job: key presses from Ctrl+K to the verdict' -Ms (2 + 10 + 1)
    Send-TesterKeys '^1' -AfterMs 600
}

# ======================================================================== the Addresses view
function Invoke-TesterStepADDR {
    Set-TesterStep 'addresses-job'
    Send-TesterKeys '^1' -AfterMs 600
    $p = Invoke-TesterPalette -Query 'addresses' -NoEnter
    $items = @($p.Items | Where-Object { $_ -like '*Addresses:*' })
    $failing = @($items | Where-Object { $_ -like '*Addresses: failing*' }).Count -gt 0
    Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 400
    Add-TesterCheck -Id 'A.1-find' -Expect 'Ctrl+K, "addresses": the view is in the palette ("Addresses: all N", and "failing" / "not contacted" when the run has such)' -Result $(if (@($items | Where-Object { $_ -like '*Addresses: all*' }).Count -eq 1) { 'Pass' } else { 'Fail' }) -Seen ('{0} entries; failing offered: {1}' -f $items.Count, $failing) -Shot 'auto'
    $query = $(if ($failing) { 'addresses: failing' } else { 'addresses: all' })
    [void](Invoke-TesterPalette -Query $query); Start-Sleep -Milliseconds 1500
    $nav = Get-TesterNavSelected
    $showing = Get-TesterIdName -Id 'TxtPkiAddrShowing'
    $summary = Get-TesterIdName -Id 'TxtPkiAddrSummary'
    $inGrid = Test-TesterFocusIn -Id 'PkiAddrGrid'
    Add-TesterCheck -Id 'A.2-open' -Expect 'Enter opens "CAs and templates" on the Addresses view with the filter of the entry; the summary and "Showing N of M addresses" are read; the keyboard is in the table' -Result $(if ($nav -eq 'CAs and templates' -and $showing -match '^Showing (all )?\d+' -and $summary -match '^\d+ address' -and $inGrid) { 'Pass' } else { 'Fail' }) -Seen ("page: '{0}'; '{1}'; summary: '{2}'; focus in the table: {3}" -f $nav, $showing, ($summary -replace '[^\x20-\x7E]', '/'), $inGrid) -Shot 'auto'
    Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 700
    Send-TesterKeys '{UP}' -KeepFocus -AfterMs 700
    $grid = Find-TesterById -Id 'PkiAddrGrid'
    $rowName = ''
    foreach ($it in @(Find-TesterAll -Root $grid -Type DataItem)) { try { $sp = $it.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern); if ($sp.Current.IsSelected) { $rowName = [string]$it.Current.Name; break } } catch { } }
    $title = Get-TesterPaneTitle
    $words = @('Failing', 'Critical', 'Warning', 'Pass', 'Not contacted', 'Check failed') | Where-Object { $rowName -match ('(^|, )' + [regex]::Escape($_) + '($|,| )') }
    Add-TesterCheck -Id 'A.3-row' -Expect 'The arrow keys choose an address; the row is read as "address, kind, result" with the result as a word; the details pane shows the address' -Result $(if ($rowName -match '^[a-z]+://' -and @($words).Count -ge 1 -and $title) { 'Pass' } else { 'Fail' }) -Seen ("row read as an address: {0}; result word(s): {1}; pane has a title: {2}" -f ($rowName -match '^[a-z]+://'), (@($words) -join ', '), [bool]$title) -Shot 'auto'
    Set-TesterClipboard -Text 'tester: nothing copied yet'
    Send-TesterKeys '^c' -KeepFocus -AfterMs 800
    $clip = [string](Get-TesterClipboard)
    Add-TesterCheck -Id 'A.4-copy' -Expect 'Ctrl+C on one row copies the address alone, the text the row begins with' -Result $(if ($clip -match '^[a-z]+://\S' -and $clip -notmatch "`n" -and $rowName.StartsWith($clip, [StringComparison]::Ordinal)) { 'Pass' } else { 'Fail' }) -Seen ("clipboard is one address: {0}; the row begins with it: {1}" -f ($clip -match '^[a-z]+://\S' -and $clip -notmatch "`n"), $rowName.StartsWith($clip, [StringComparison]::Ordinal))
    Send-TesterKeys '^f' -AfterMs 400
    $inSearch = Test-TesterFocusIn -Id 'FltPkiAddr'
    [System.Windows.Forms.SendKeys]::SendWait('zzqq-no-such-address'); Start-Sleep -Milliseconds 900
    $none = Get-TesterIdName -Id 'TxtPkiAddrShowing'; $emptyTitle = Get-TesterIdName -Id 'TxtPkiAddrEmptyTitle'
    Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 800
    $after = Get-TesterIdName -Id 'TxtPkiAddrShowing'
    Add-TesterCheck -Id 'A.5-search' -Expect 'Ctrl+F goes to the search of the view; a search with no match says so in words; Esc clears it' -Result $(if ($inSearch -and $none -match '^Showing 0 of' -and $emptyTitle -eq 'No address matches' -and $after -ne $none) { 'Pass' } else { 'Fail' }) -Seen ("in the search box: {0}; '{1}' / '{2}'; after Esc '{3}'" -f $inSearch, $none, $emptyTitle, $after) -Shot 'auto'
    Add-TesterTiming -What 'Addresses job: key presses from Ctrl+K to the address on the clipboard' -Ms (2 + $query.Length + 1 + 2 + 2)
    Send-TesterKeys '^1' -AfterMs 600
}
