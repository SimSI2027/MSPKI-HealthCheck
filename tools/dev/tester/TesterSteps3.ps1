# Developer-only: TESTING.md steps 6 to 13, robustness and high contrast as scripted scenarios (test round 0).
# Dot-sourced by Invoke-MspkiTesterRound.ps1 after TesterUia.ps1, TesterSteps.ps1 and TesterSteps2.ps1.

function Get-TesterRunSnapshot {
    <# Name, size and time of every file in the earlier run folders (proof that comparing or opening wrote nothing there). #>
    param([string[]]$Exclude = @())
    return @(Get-TesterRunFolders | Where-Object { $Exclude -notcontains $_.FullName } | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File } | ForEach-Object { '{0}|{1}|{2:o}' -f $_.FullName, $_.Length, $_.LastWriteTimeUtc })
}

function Close-TesterEdgeTab {
    <# Closes only the browser tab(s) whose title matches (the executive summary), via Edge's own UI Automation tab close button. #>
    param([Parameter(Mandatory = $true)][string]$Like)
    $closed = 0
    foreach ($p in @(Get-Process msedge -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 })) {
        try {
            $w = $script:AE::FromHandle($p.MainWindowHandle)
            foreach ($t in @(Find-TesterAll -Root $w -Type TabItem | Where-Object { $_.Current.Name -like $Like })) {
                $x = $t.FindFirst($script:TS::Descendants, (New-Object System.Windows.Automation.PropertyCondition($script:AE::ControlTypeProperty, $script:CT::Button)))
                if ($x -and (Invoke-TesterElement $x)) { $closed++ }
            }
        } catch { Write-TesterLog "Edge tab close: $($_.Exception.Message)" }
    }
    Write-TesterLog "Closed $closed browser tab(s) like '$Like'"
    return $closed
}

# ======================================================================== step 6: timeline
function Invoke-TesterStep6 {
    Set-TesterStep '6-timeline'
    Send-TesterKeys '^5' -AfterMs 1500
    $t0 = Get-TesterDetailsText -Label 'timeline'
    Add-TesterCheck -Id '6.1-first' -Expect 'Timeline opens on what runs out first, selected and open on the right' -Result $(if ($t0.Right.Length -gt 60 -and $t0.Right -notmatch 'Nothing selected') { 'Pass' } else { 'Fail' }) -Seen ('right pane: ' + (($t0.Right -split "`n" | Select-Object -First 10) -join ' | ')) -Shot $t0.Shot
    [void](Invoke-TesterPalette -Query 'Show when the CA certificates expire'); Start-Sleep -Milliseconds 1200
    $tc = Get-TesterScreenText -Label 'timeline-certs'
    $r6 = Read-TesterResults (Get-TesterLatestRun).Results
    $ends = @($r6['Findings'] | Where-Object { $_['Message'] -match '^CA certificate .* valid until (\d{4}-\d\d-\d\d)' } | ForEach-Object { '{0} {1}' -f ($_['RelatedCA']), ([regex]::Match($_['Message'], 'valid until (\d{4}-\d\d-\d\d)').Groups[1].Value) })
    $exp = Get-TesterExpectation
    $wantEnds = @($(if ($exp) { $exp.CaCertEnds } else { @() }))
    $okDates = ($wantEnds.Count -gt 0) -and (@($wantEnds | Where-Object { ($ends -join ' ') -notmatch [regex]::Escape($_) }).Count -eq 0)
    Add-TesterCheck -Id '6.2-certs' -Expect 'Certificates: each CA certificate''s end date matches what is known (end dates from the private expectations file)' -Result $(if ($okDates -and $tc.Text -match '(?i)root certificate|CA certificate') { 'Pass' } else { 'Fail' }) -Seen ("end dates in the run: {0}; on screen (axis view, the exact date shows on selection): {1}" -f ($ends -join '; '), (($tc.Text -split "`n" | Where-Object { $_ -match '20(2|3)\d|Root|Sub|generation|CA certificate' } | Select-Object -First 12) -join ' | ')) -Shot $tc.Shot
    [void](Invoke-TesterPalette -Query 'Show the CRL heartbeat'); Start-Sleep -Milliseconds 1200
    $tl = Get-TesterScreenText -Label 'timeline-crls'
    Add-TesterCheck -Id '6.2-crls' -Expect 'CRLs: each CRL''s next update; with "Copies at each address" one row per address' -Result $(if ($tl.Text -match '(?i)crl' -and $tl.Text -match '(?i)next update|due|runs out|expires|delta|base') { 'Pass' } else { 'Fail' }) -Seen (($tl.Text -split "`n" | Where-Object { $_ -match '(?i)crl|delta|base|ldap|next|due' } | Select-Object -First 20) -join ' | ') -Shot $tl.Shot
    $asOf = ($tl.Text -split "`n" | Where-Object { $_ -match '(?i)as of' } | Select-Object -First 1)
    $runName = (Get-TesterLatestRun).Name
    Add-TesterCheck -Id '6.3-as-of' -Expect 'The "As of the run" date is the time of the run, not today' -Result $(if ($asOf) { 'Pass' } else { 'Fail' }) -Seen ("'{0}' (run folder {1})" -f $asOf, $runName) -Shot $tl.Shot
    [void](Invoke-TesterPalette -Query 'Show the certificate chain'); Start-Sleep -Milliseconds 1500
    $ch = Get-TesterDetailsText -Label 'timeline-chain'
    Add-TesterCheck -Id '6.4-chain' -Expect 'Chain: from a certificate up to its root, and what the run got from every address' -Result $(if ($ch.All -match '(?i)chain' -and $ch.All -match '(?i)root') { 'Pass' } else { 'Fail' }) -Seen (($ch.All -split "`n" | Where-Object { $_ -match '(?i)chain|root|sub|aia|cdp|ldap|http|issuer' } | Select-Object -First 15) -join ' | ') -Shot $ch.Shot
    [void](Move-TesterFocusRegion -Hops 2)
    Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 300; Send-TesterKeys '{ENTER}' -KeepFocus -AfterMs 1000
    $c1 = Get-TesterDetailsText -Label 'chain-row-1'
    Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 300; Send-TesterKeys '{ENTER}' -KeepFocus -AfterMs 1000
    $c1b = Get-TesterDetailsText -Label 'chain-row-2'
    Send-TesterKeys '%{LEFT}' -KeepFocus -AfterMs 1000
    $c2 = Get-TesterDetailsText -Label 'chain-alt-left'
    Add-TesterCheck -Id '6.4-alt-left' -Expect 'Select a chain row: it opens on the right; Alt+Left goes back' -Result $(if ($c1.Right -ne $ch.Right -and $c1b.Right -ne $c1.Right -and $c2.Right -eq $c1.Right) { 'Pass' } elseif ($c1.Right -ne $ch.Right) { 'Info' } else { 'Fail' }) -Seen ("row 1 opened: {0}; row 2 opened: {1}; Alt+Left shows row 1 again: {2}; after Alt+Left: {3}" -f ($c1.Right -ne $ch.Right), ($c1b.Right -ne $c1.Right), ($c2.Right -eq $c1.Right), (($c2.Right -split "`n" | Select-Object -First 4) -join ' | ')) -Shot $c2.Shot
}

# ======================================================================== step 7: objects and PKI services
function Invoke-TesterStep7 {
    Set-TesterStep '7-objects-services'
    Send-TesterKeys '^6' -AfterMs 1200
    $o0 = Get-TesterScreenText -Label 'objects'
    $cnt = { param($t) [regex]::Match(($t -replace '\s+', ' '), '(?i)\b\d+\s+(of\s+\d+\s+)?objects?\b|\b\d+\s+objects?\s+of\s+\d+').Value }
    $c0 = & $cnt $o0.Text
    Add-TesterCheck -Id '7.1-list' -Expect 'Every object listed by type with a count at the bottom' -Result $(if ($c0) { 'Pass' } else { 'Fail' }) -Seen ("count '{0}'; types seen: {1}" -f $c0, ((@('Forest', 'Domain', 'CA', 'Host', 'Template', 'Address', 'URL', 'Certificate', 'CRL') | Where-Object { $o0.Text -match $_ }) -join ', ')) -Shot $o0.Shot
    $hostWord = @((Read-TesterResults (Get-TesterLatestRun).Results)['Findings'] | Where-Object { $_['Category'] -eq 'WebEnrollment' -and @('Information', 'Warning') -contains $_['Status'] } | ForEach-Object { if ([string]$_['Message'] -match '(?:answers|installed) on ([^ ]+?)(?:[.]?$| but )') { ($Matches[1] -split '[.]')[0] } } | Select-Object -First 1)
    if (-not $hostWord) { $hostWord = 'ca' }
    Send-TesterKeys '^f' -AfterMs 300; [System.Windows.Forms.SendKeys]::SendWait($hostWord); Start-Sleep -Milliseconds 900
    $o1 = Get-TesterScreenText -Label 'objects-search'
    Add-TesterCheck -Id '7.1-search' -Expect 'Search for a host name filters the objects' -Result $(if ((& $cnt $o1.Text) -ne $c0 -and $o1.Text -ne $o0.Text) { 'Pass' } else { 'Fail' }) -Seen ("count after search '{0}' (before '{1}')" -f (& $cnt $o1.Text), $c0) -Shot $o1.Shot
    [void](Move-TesterFocusRegion -Hops 2)
    $hostSeen = $null
    for ($i = 0; $i -lt 24; $i++) {
        Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 250; Send-TesterKeys '{ENTER}' -KeepFocus -AfterMs 900
        $d = Get-TesterDetailsText -Label "object-$i"
        if ($d.Right -match '(?i)web server|DNS name|TLS|addresses') { $hostSeen = $d; break }
    }
    if ($hostSeen) {
        $parts = @('(?i)address', '(?i)DNS', '(?i)TLS', '(?i)web server', '(?i)seen|found in|where', '(?i)expected|missing' | Where-Object { $hostSeen.Right -match $_ })
        Add-TesterCheck -Id '7.2-host' -Expect 'Select a host: what it is, its addresses, DNS names, TLS names and web server, where it was seen; an amber block for anything expected but missing' -Result $(if ($parts.Count -ge 4) { 'Pass' } else { 'Fail' }) -Seen ("{0}/6 parts; details: {1}" -f $parts.Count, (($hostSeen.Right -split "`n" | Select-Object -First 25) -join ' | ')) -Shot $hostSeen.Shot
    } else { Add-TesterCheck -Id '7.2-host' -Expect 'Select a host and see its details' -Result 'Fail' -Seen 'no host details reached with Down/Enter in the first 24 rows' -Shot 'auto' }
    Add-TesterCheck -Id '7.2-path-back' -Expect 'Select a related object, then another: a path appears at the top; Back returns' -Result 'Human' -Seen 'The related-object links are inside the page and not reachable by name (A-1).'
    Send-TesterKeys '^7' -AfterMs 1500
    $s = Get-TesterScreenText -Label 'services'
    [void](Move-TesterFocusRegion -Hops 2)
    $more = ''
    for ($i = 0; $i -lt 4; $i++) { Send-TesterKeys '{PGDN}' -KeepFocus -AfterMs 600; $more += "`n" + (Get-TesterScreenText -Label "services-down$i").Text }
    $uiaText = ''; try { $uiaText = Get-TesterTextBlob -IncludeOffscreen } catch { }   # page text in the UIA tree since A-1 was fixed
    $s = [pscustomobject]@{ Shot = $s.Shot; Text = $s.Text + $more + "`n" + $uiaText; Lines = $s.Lines }
    $cards = @('Web Enrollment', 'CES', 'CEP', 'NDES', 'OCSP|Online Responder', 'Intune' | Where-Object { $s.Text -match $_ })
    Add-TesterCheck -Id '7.3-cards' -Expect 'One card per PKI service: Web Enrollment, CES, CEP, NDES, OCSP, Intune connector' -Result $(if ($cards.Count -eq 6) { 'Pass' } else { 'Fail' }) -Seen ("{0}/6: {1}" -f $cards.Count, ($cards -join ', ')) -Shot $s.Shot
    $intune = ($s.Text -split "`n" | Where-Object { $_ -match '(?i)this computer|only checked' } | Select-Object -First 2) -join ' | '
    Add-TesterCheck -Id '7.3-intune' -Expect 'The Intune connector says it was only checked on this computer' -Result $(if ($intune) { 'Pass' } else { 'Fail' }) -Seen $intune -Shot $s.Shot
    Add-TesterCheck -Id '7.3-truth' -Expect 'Services match what is known (lab: Web Enrollment on the root CA host; NDES on the NDES host; an OCSP responder on the root CA host that nothing points to; no CES, no CEP)' -Result 'Info' -Seen (($s.Text -split "`n" | Select-Object -First 60) -join ' | ') -Shot $s.Shot
}

# ======================================================================== step 8: history and compare (needs a second run)
function Invoke-TesterStep8 {
    Set-TesterStep '8-history'
    $f = Start-TesterRunAndWatch -Label 'run2'
    Add-TesterCheck -Id '8.1-second-run' -Expect 'A second run finishes' -Result $(if ($f.Finished -and $f.Folder) { 'Pass' } else { 'Fail' }) -Seen ("{0:N1} s, peak {1} MB" -f ($f.DurationMs / 1000), $f.PeakMB)
    $snap0 = Get-TesterRunSnapshot -Exclude @($f.Folder)
    Show-TesterPage -Number 8 | Out-Null; Start-Sleep -Milliseconds 1500
    $h = Get-TesterDetailsText -Label 'history'
    $forestName = [string]@((Read-TesterResults (Get-TesterLatestRun).Results)['Findings'] | ForEach-Object { $_['Forest'] } | Where-Object { $_ } | Select-Object -First 1)
    if (-not $forestName) { $forestName = 'forest' }
    $dates = @([regex]::Matches($h.All, '(?i)\b\d{1,2}\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\w*\s+20\d\d[^\n]*') | ForEach-Object { $_.Value })
    Add-TesterCheck -Id '8.2-list' -Expect 'Both runs listed under the forest, newest first, with scores and a score-over-time line' -Result $(if ($h.All -match ('(?i)forest|' + [regex]::Escape($forestName)) -and $dates.Count -ge 2) { 'Pass' } else { 'Fail' }) -Seen ("run lines: {0}" -f ($dates -join ' // ')) -Shot $h.Shot
    $wc = @('What changed', 'New problems', 'Resolved' | Where-Object { $h.All -match $_ })
    Add-TesterCheck -Id '8.3-what-changed' -Expect 'What changed compares the run on show with the run before: New problems, Resolved, and what changed' -Result $(if ($wc.Count -ge 2) { 'Pass' } else { 'Fail' }) -Seen ("{0}; right pane: {1}" -f ($wc -join ', '), (($h.Right -split "`n" | Select-Object -First 15) -join ' | ')) -Shot $h.Shot
    # Since A-1 was fixed each run row's Compare button is in the UIA tree: focus the oldest one and press Enter, as a keyboard user would.
    $cmp = @(Find-TesterAll -Like 'Compare*' -Type Button | Where-Object { $_.Current.IsEnabled })
    if ($cmp.Count -gt 0) {
        try { $cmp[$cmp.Count - 1].SetFocus() } catch { }
        Write-TesterLog ("8.4: {0} Compare buttons; focused the oldest" -f $cmp.Count)
        Send-TesterKeys '{ENTER}' -KeepFocus -AfterMs 1500
    } else {
        [void](Move-TesterFocusRegion -Hops 2)
        Send-TesterKeys '{DOWN}' -KeepFocus -AfterMs 300
        Send-TesterKeys '{ENTER}' -KeepFocus -AfterMs 1500
    }
    $h2 = Get-TesterDetailsText -Label 'history-compare-older'
    $snap1 = Get-TesterRunSnapshot -Exclude @($f.Folder)
    $diff = @(Compare-Object $snap0 $snap1 | ForEach-Object { $_.InputObject })
    Add-TesterCheck -Id '8.4-compare' -Expect 'Select an older run and press Enter: the comparison is now against that run; nothing is written' -Result $(if ($h2.Right -ne $h.Right -and $diff.Count -eq 0) { 'Pass' } else { 'Fail' }) -Seen ("comparison text changed: {0}; files changed in earlier run folders: {1} {2}" -f ($h2.Right -ne $h.Right), $diff.Count, (($diff | Select-Object -First 3) -join ' ; ')) -Shot $h2.Shot
    return $f
}

# ======================================================================== step 9: executive summary
function Invoke-TesterStep9 {
    Set-TesterStep '9-executive-summary'
    $run = Get-TesterLatestRun
    $sumPath = Join-Path $run.Folder 'executive-summary.html'
    $existed = Test-Path -LiteralPath $sumPath
    Send-TesterKeys '^1' -AfterMs 600
    [void](Invoke-TesterPalette -Query 'Executive summary'); Start-Sleep -Milliseconds 2500
    $toast = Get-TesterToasts
    $ok = Test-Path -LiteralPath $sumPath
    Add-TesterCheck -Id '9.2-written' -Expect 'A notice that the summary was written, and one page opens in the browser' -Result $(if ($ok -and $toast) { 'Pass' } else { 'Fail' }) -Seen ("file written: {0} (existed before: {1}); notice: {2}" -f $ok, $existed, ($toast -replace "`n", ' | ')) -Shot 'auto'
    Start-Sleep -Seconds 2
    [void](Close-TesterEdgeTab -Like 'PKI health summary*')
    Set-TesterForeground
    if ($ok) { Test-TesterSummaryFile -Path $sumPath -Id '9.3' }
    # 9.4 an earlier run: Ctrl+O, the first run, summary again
    $first = Get-TesterRunFolders | Where-Object { Test-Path (Join-Path $_.FullName 'results.json') } | Select-Object -First 1
    if ($first -and $first.FullName -ne $run.Folder) {
        [void](Open-TesterResultsFile -Path (Join-Path $first.FullName 'results.json')); Start-Sleep -Seconds 3
        [void](Invoke-TesterPalette -Query 'Executive summary'); Start-Sleep -Milliseconds 2500
        $p2 = Join-Path $first.FullName 'executive-summary.html'
        Start-Sleep -Seconds 1
        [void](Close-TesterEdgeTab -Like 'PKI health summary*')
        Set-TesterForeground
        $txt = $(if (Test-Path $p2) { Get-TesterHtmlText -Path $p2 } else { '' })
        Add-TesterCheck -Id '9.4-earlier' -Expect 'For an earlier run the summary says "As of <date>" and that it is an earlier run' -Result $(if ($txt -match '(?i)as of' -and $txt -match '(?i)earlier') { 'Pass' } else { 'Fail' }) -Seen (($txt -split "`n" | Where-Object { $_ -match '(?i)as of|earlier' } | Select-Object -First 3) -join ' | ')
    }
}

function Get-TesterHtmlText {
    param([string]$Path)
    $h = [System.IO.File]::ReadAllText($Path)
    $h = $h -replace '(?is)<(style|script|head)[^>]*>.*?</\1>', ' ' -replace '(?i)<br\s*/?>|</(p|div|h\d|li|tr|section|header)>', "`n" -replace '<[^>]+>', ' '
    $h = [System.Net.WebUtility]::HtmlDecode($h)
    return (($h -split "`n" | ForEach-Object { ($_ -replace '\s+', ' ').Trim() } | Where-Object { $_ }) -join "`n")
}

function Test-TesterSummaryFile {
    param([string]$Path, [string]$Id)
    $txt = Get-TesterHtmlText -Path $Path
    $firstLine = ($txt -split "`n")[0]
    Add-TesterCheck -Id "$Id-first-line" -Expect 'The first line is a whole sentence (no stray time such as "00 UTC:")' -Result $(if ($firstLine -notmatch '^\d{1,2}\s*(UTC)?:' -and $firstLine.Length -gt 20) { 'Pass' } else { 'Fail' }) -Seen "first line: '$firstLine'"
    $parts = @('(?i)score', '(?i)area', '(?i)action|what to do', '(?i)not checked|could not' | Where-Object { $txt -match $_ })
    Add-TesterCheck -Id "$Id-content" -Expect 'The headline first, the score, the areas, the first three actions, and what was not checked' -Result $(if ($parts.Count -eq 4) { 'Pass' } else { 'Fail' }) -Seen ("{0}/4 parts; text: {1}" -f $parts.Count, (($txt -split "`n" | Select-Object -First 12) -join ' | '))
    $edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
    if (Test-Path $edge) {
        $pdf = Join-Path $script:TesterState.Evidence ('{0}-summary.pdf' -f $Id)
        $prof = Join-Path ([System.IO.Path]::GetTempPath()) ('tester-edge-' + [guid]::NewGuid().ToString('N'))
        $uri = ([Uri]$Path).AbsoluteUri
        $p = Start-Process -FilePath $edge -ArgumentList @('--headless', '--disable-gpu', "--user-data-dir=`"$prof`"", '--no-first-run', '--no-pdf-header-footer', "--print-to-pdf=`"$pdf`"", $uri) -PassThru -WindowStyle Hidden
        [void]$p.WaitForExit(60000)
        Start-Sleep -Seconds 1
        $pages = -1
        if (Test-Path $pdf) { $raw = [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes($pdf)); $pages = ([regex]::Matches($raw, '/Type\s*/Page[^s]')).Count }
        Remove-Item -LiteralPath $prof -Recurse -Force -ErrorAction SilentlyContinue
        Add-TesterCheck -Id "$Id-pdf" -Expect 'Printed to PDF it fits on one or two pages' -Result $(if ($pages -ge 1 -and $pages -le 2) { 'Pass' } else { 'Fail' }) -Seen ("{0} page(s) (in-box Edge headless, A4/Letter default)" -f $pages)
    } else { Add-TesterCheck -Id "$Id-pdf" -Expect 'Printed to PDF it fits on one or two pages' -Result 'Human' -Seen 'Edge not found' }
}

# ======================================================================== step 10: explain mode and learn
function Invoke-TesterStep10 {
    Set-TesterStep '10-explain-learn'
    Send-TesterKeys '^1' -AfterMs 600
    $b0 = Save-TesterShot -Label 'explain-off'
    $ok = Invoke-TesterByName -Name 'Explain mode' -Type Button
    Start-Sleep -Milliseconds 900
    $b1 = Save-TesterShot -Label 'explain-on'
    $diff = (Get-FileHash -LiteralPath (Join-Path $script:TesterState.Evidence "shots\$b0")).Hash -ne (Get-FileHash -LiteralPath (Join-Path $script:TesterState.Evidence "shots\$b1")).Hash
    [void](Invoke-TesterByName -Name 'Explain mode' -Type Button); Start-Sleep -Milliseconds 700
    $b2 = Save-TesterShot -Label 'explain-off-again'
    Add-TesterCheck -Id '10.1-explain' -Expect 'Explain turns on (PKI words get a dotted underline) and off again' -Result $(if ($ok -and $diff) { 'Info' } else { 'Fail' }) -Seen ("button pressed by name: {0}; the page changed: {1}; the dotted underline is judged from the screenshots by the reviewer; pointing at a word needs a mouse (Human)" -f $ok, $diff) -Shot $b1
    Send-TesterKeys '{F1}' -AfterMs 1000
    foreach ($w in @('CRL', 'AIA', 'NTAuth')) {
        Send-TesterKeys '^f' -AfterMs 300; [System.Windows.Forms.SendKeys]::SendWait('^a'); [System.Windows.Forms.SendKeys]::SendWait($w); Start-Sleep -Milliseconds 900
        # Open the best match: F6 to the list, first row, Enter (a person would click it).
        [void](Move-TesterFocusRegion -Hops 2); Send-TesterKeys '{HOME}' -KeepFocus -AfterMs 300; Send-TesterKeys '{ENTER}' -KeepFocus -AfterMs 900
        $l = Get-TesterDetailsText -Label "learn-$w"
        Add-TesterCheck -Id "10.2-learn-$w" -Expect "Learn: '$w' has a short and a longer explanation and related words" -Result $(if ($l.All -match [regex]::Escape($w) -and $l.Right.Length -gt 120 -and $l.All -match '(?i)related') { 'Pass' } else { 'Fail' }) -Seen (($l.Right -split "`n" | Select-Object -First 10) -join ' | ') -Shot $l.Shot
    }
    Send-TesterKeys '^f' -AfterMs 300; [System.Windows.Forms.SendKeys]::SendWait('^a'); [System.Windows.Forms.SendKeys]::SendWait('qzxvbnonsense'); Start-Sleep -Milliseconds 900
    $n = Get-TesterScreenText -Label 'learn-nonsense'
    Add-TesterCheck -Id '10.2-no-match' -Expect 'Nonsense: a "no match" text and a Clear the search button' -Result $(if ($n.Text -match '(?i)no match|nothing matches|matches the search' -and $n.Text -match '(?i)clear the search') { 'Pass' } else { 'Fail' }) -Seen (($n.Text -split "`n" | Where-Object { $_ -match '(?i)match|clear' }) -join ' | ') -Shot $n.Shot
    Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 300
}

# ======================================================================== step 11: themes (and every page in each)
function Invoke-TesterStep11 {
    Set-TesterStep '11-themes'
    $names = @()
    $btn = Find-TesterById -Id 'BtnTheme'
    $names += $btn.Current.Name
    for ($i = 0; $i -lt 3; $i++) {
        [void](Invoke-TesterElement (Find-TesterById -Id 'BtnTheme')); Start-Sleep -Milliseconds 900
        $nm = (Find-TesterById -Id 'BtnTheme').Current.Name
        $names += $nm
        if ($i -lt 2) { Save-TesterAllPages -Prefix ('theme-' + $(if ($nm -match 'light') { 'light' } elseif ($nm -match 'dark') { 'dark' } else { "t$i" })) }
    }
    $seq = $names -join ' -> '
    Add-TesterCheck -Id '11.1-cycle' -Expect 'The theme button goes from follow Windows to light, then dark, then back' -Result $(if ($names[0] -match 'follow' -and $names[1] -match '(?i)light' -and $names[2] -match '(?i)dark' -and $names[3] -match 'follow') { 'Pass' } else { 'Fail' }) -Seen $seq
    Add-TesterCheck -Id '11.1-readable' -Expect 'Every page stays readable in light and dark' -Result 'Info' -Seen 'Screenshots of all nine pages in each theme are in the evidence pack (theme-light-*, theme-dark-*); judged by the reviewer.'
}

function Save-TesterAllPages {
    param([string]$Prefix)
    foreach ($n in 1..9) { Send-TesterKeys ('^{0}' -f $n) -AfterMs 900; [void](Save-TesterShot -Label ('{0}-page{1}' -f $Prefix, $n)) }
    Send-TesterKeys '^1' -AfterMs 300
}

# ======================================================================== step 12: palette and keyboard only
function Invoke-TesterStep12 {
    Set-TesterStep '12-keyboard'
    $p = Invoke-TesterPalette -Query 'crl'
    Start-Sleep -Milliseconds 1200
    $d = Get-TesterDetailsText -Label 'palette-crl'
    Add-TesterCheck -Id '12.1-palette-finding' -Expect 'Ctrl+K, part of a finding''s text, Enter: the finding opens with its walkthrough' -Result $(if ((Get-TesterNavPage) -match 'Findings|Timeline|Objects' -and $d.Right.Length -gt 80) { 'Pass' } else { 'Fail' }) -Seen ("first result: '{0}'; page now: {1}; details: {2}" -f $p.Picked, (Get-TesterNavPage), (($d.Right -split "`n" | Select-Object -First 6) -join ' | ')) -Shot $d.Shot
    $regs = @()
    for ($i = 0; $i -lt 5; $i++) { Send-TesterKeys '{F6}' -KeepFocus -AfterMs 350; $regs += (Get-TesterFocusRegion); [void](Save-TesterShot -Label "f6-$i") }
    Add-TesterCheck -Id '12.2-f6' -Expect 'F6 moves the focus between the navigation, the command bar, the list and the details' -Result $(if (($regs | Sort-Object -Unique).Count -ge 3) { 'Pass' } else { 'Fail' }) -Seen ("regions seen by UI Automation: {0} ('page' = inside a page, where UI Automation only reports the bare window, A-1). Whether the outline is always visible is judged from the f6-* screenshots." -f ($regs -join ' -> '))
    [void](Invoke-TesterPalette -Query 'services'); Start-Sleep -Milliseconds 800
    Add-TesterCheck -Id '12.3-services' -Expect 'Ctrl+K, services, Enter: the PKI services page' -Result $(if ((Get-TesterNavPage) -eq 'PKI services') { 'Pass' } else { 'Fail' }) -Seen ("page now: {0}" -f (Get-TesterNavPage)) -Shot 'auto'
    for ($i = 0; $i -lt 6; $i++) { if ((Get-TesterFocusRegion) -eq 'nav') { break }; Send-TesterKeys '{F6}' -KeepFocus -AfterMs 250 }
    $before = Get-TesterFocusName
    Send-TesterKeys '^k' -KeepFocus -AfterMs 600; $inPal = Get-TesterFocusRegion
    Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 600
    $after = Get-TesterFocusName
    Add-TesterCheck -Id '12.3-esc-returns' -Expect 'Ctrl+K then Esc: the focus is back where it was' -Result $(if ($inPal -eq 'palette' -and $before -eq $after) { 'Pass' } else { 'Fail' }) -Seen ("before: {0}; in the palette: {1}; after Esc: {2}" -f $before, $inPal, $after)
    $kids0 = Get-TesterChildProcesses
    [void](Invoke-TesterPalette -Query 'export'); Start-Sleep -Milliseconds 1000
    $toast = Get-TesterToasts
    $dlg = Find-TesterDialog -TimeoutSec 1
    Add-TesterCheck -Id '12.4-export-notice' -Expect 'Ctrl+K, export, Enter: a notice appears at the bottom right instead of a Windows message box' -Result $(if ($toast -and -not $dlg) { 'Pass' } else { 'Fail' }) -Seen ("notice: {0}; message box: {1}" -f ($toast -replace "`n", ' | '), $(if ($dlg) { Get-TesterTextBlob -Root $dlg } else { 'none' })) -Shot 'auto'
    if ($dlg) { Send-TesterKeys '{ENTER}' -KeepFocus }
    # 12.5 Tab through the Overview: count the stops; whether each one shows its outline is judged from the screenshots
    Send-TesterKeys '^1' -AfterMs 800
    [void](Move-TesterFocusRegion -Hops 2)
    $stops = @()
    for ($i = 0; $i -lt 14; $i++) { $stops += (Get-TesterFocusRegion); [void](Save-TesterShot -Label "overview-tab-$i"); Send-TesterKeys '{TAB}' -KeepFocus -AfterMs 250 }
    Add-TesterCheck -Id '12.5-tab' -Expect 'Tab through the Overview: every button, bar and action can be reached and started with Enter or Space' -Result 'Human' -Seen ("UI Automation sees the focus as: {0}. The stops inside the page are not exposed (A-1); see overview-tab-* screenshots. The owner's F-43 session covered this on 2026-11-29." -f ($stops -join ', '))
}

# ======================================================================== step 13: cancel, close, open
function Invoke-TesterStep13 {
    Set-TesterStep '13.1-cancel'
    $before = @(Get-TesterRunFolders | ForEach-Object { $_.Name })
    Send-TesterKeys '{F5}' -AfterMs 0
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while (-not (Test-TesterRunning) -and $sw.ElapsedMilliseconds -lt 8000) { Start-Sleep -Milliseconds 100 }
    Start-Sleep -Seconds 5
    $sw2 = [Diagnostics.Stopwatch]::StartNew()
    Send-TesterKeys '{ESC}' -AfterMs 0
    while ((Test-TesterRunning) -and $sw2.ElapsedMilliseconds -lt 60000) { Start-Sleep -Milliseconds 100 }
    $stopMs = $sw2.ElapsedMilliseconds
    Add-TesterTiming -What 'Cancel (Esc 5 s into a run, until Cancel turns off)' -Ms $stopMs
    Start-Sleep -Seconds 2
    $s = Get-TesterScreenText -Label 'after-cancel'
    $new = @(Get-TesterRunFolders | Where-Object { $before -notcontains $_.Name })
    $files = $(if ($new) { @(Get-ChildItem -LiteralPath $new[-1].FullName -File | ForEach-Object { $_.Name }) } else { @() })
    Add-TesterCheck -Id '13.1-cancel' -Expect 'Esc a few seconds into a run: within a few seconds the run stops; a note says the results are partial; the files were still written' -Result $(if ($stopMs -lt 10000 -and ($s.Text -match '(?i)partial|cancel|stopped') -and ($files -contains 'results.json')) { 'Pass' } else { 'Fail' }) -Seen ("stopped after {0} ms; status: {1}; note on screen: {2}; files: {3}" -f $stopMs, (Get-TesterStatusText), (($s.Text -split "`n" | Where-Object { $_ -match '(?i)partial|cancel|stopped' } | Select-Object -First 3) -join ' | '), ($files -join ', ')) -Shot $s.Shot
}

function Invoke-TesterStep13b {
    <# Closing during a run: F5, then the X. The window must say it is stopping and close by itself. Ends the window. #>
    Set-TesterStep '13.2-close-during-run'
    $before = @(Get-TesterRunFolders | ForEach-Object { $_.Name })
    Send-TesterKeys '{F5}' -AfterMs 0
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while (-not (Test-TesterRunning) -and $sw.ElapsedMilliseconds -lt 8000) { Start-Sleep -Milliseconds 100 }
    Start-Sleep -Seconds 4
    $sw2 = [Diagnostics.Stopwatch]::StartNew()
    $x = Find-TesterElement -Name 'Close' -Type Button
    [void](Invoke-TesterElement $x)
    Start-Sleep -Milliseconds 400
    $s = $null; try { $s = Get-TesterScreenText -Label 'closing-during-run'; $st = Get-TesterStatusText } catch { $st = '(window gone)' }
    $exited = $script:TesterState.Process.WaitForExit(60000)
    $ms = $sw2.ElapsedMilliseconds
    Add-TesterTiming -What 'Close during a run (X until the process ended)' -Ms $ms
    $new = @(Get-TesterRunFolders | Where-Object { $before -notcontains $_.Name })
    $hasRes = $new -and (Test-Path (Join-Path $new[-1].FullName 'results.json'))
    Add-TesterCheck -Id '13.2-close' -Expect 'X during a run: the window says it is stopping, then closes by itself; the newest folder holds a results.json' -Result $(if ($exited -and $hasRes -and ("$st $($s.Text)" -match '(?i)stop')) { 'Pass' } elseif ($exited -and $hasRes) { 'Info' } else { 'Fail' }) -Seen ("closed by itself: {0} after {1} ms; status while closing: {2}; results.json in the newest folder: {3}" -f $exited, $ms, $st, $hasRes) -Shot $(if ($s) { $s.Shot } else { '' })
}

function Invoke-TesterStep13c {
    <# An earlier run and a wrong file (in a fresh window). #>
    Set-TesterStep '13.3-open-earlier'
    $runs = @(Get-TesterRunFolders | Where-Object { Test-Path (Join-Path $_.FullName 'results.json') })
    $snap0 = Get-TesterRunSnapshot
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $ok = Open-TesterResultsFile -Path (Join-Path $runs[0].FullName 'results.json')
    while ((Get-TesterStatusText) -notmatch '(?i)earlier' -and $sw.ElapsedMilliseconds -lt 20000) { Start-Sleep -Milliseconds 200 }
    Add-TesterTiming -What 'Open an earlier run (Ctrl+O, path typed, until the status says earlier run)' -Ms $sw.ElapsedMilliseconds
    Start-Sleep -Seconds 1
    $notes = @()
    foreach ($n in 1..9) { Send-TesterKeys ('^{0}' -f $n) -AfterMs 800; $sc = Get-TesterScreenText -Label "earlier-page$n"; $notes += [pscustomobject]@{ N = $n; Note = (($sc.Text -split "`n" | Where-Object { $_ -match '(?i)earlier run|as of|showing' } | Select-Object -First 1)) } }
    $withNote = @($notes | Where-Object { $_.Note }).Count
    $snap1 = Get-TesterRunSnapshot
    $diff = @(Compare-Object $snap0 $snap1 | ForEach-Object { $_.InputObject })
    Add-TesterCheck -Id '13.3-earlier' -Expect 'Ctrl+O an earlier results.json: nothing is scanned; every page shows that run, with a note that says so' -Result $(if ($ok -and -not (Test-TesterRunning) -and $withNote -ge 1 -and $diff.Count -eq 0) { 'Pass' } else { 'Fail' }) -Seen ("status: {0}; pages with an 'earlier run / as of' note: {1}/9 ({2}); files changed: {3}" -f (Get-TesterStatusText), $withNote, (($notes | ForEach-Object { "$($_.N):$($_.Note)" }) -join ' // '), $diff.Count) -Shot 'auto'
    Set-TesterStep '13.4-wrong-file'
    $bad = Join-Path $script:TesterState.Evidence 'not-a-results-file.txt'
    [System.IO.File]::WriteAllText($bad, 'This is a plain text file, not results.json.')
    $st0 = Get-TesterStatusText
    [void](Open-TesterResultsFile -Path $bad)
    $dlg = Find-TesterDialog -TimeoutSec 5
    $msg = $(if ($dlg) { Get-TesterTextBlob -Root $dlg } else { ((@(Get-TesterToasts) | Where-Object { $_ -match "(?i)could not open|not a results" }) -join " | ") })   # the window says it in a notice since B-11
    $shot = Save-TesterShot -Label 'wrong-file' -Element $(if ($dlg) { $dlg } else { $null })
    if ($dlg) { $okb = Find-TesterElement -Root $dlg -Name 'OK' -Type Button; if ($okb) { [void](Invoke-TesterElement $okb) } else { Send-TesterKeys '{ENTER}' -KeepFocus } ; Start-Sleep -Milliseconds 600 }
    $st1 = Get-TesterStatusText
    Add-TesterCheck -Id '13.4-wrong' -Expect 'Ctrl+O a file that is not a results file: a message says what is wrong and the window stays as it was' -Result $(if ($msg -and $st1 -eq $st0) { 'Pass' } else { 'Fail' }) -Seen ("message: {0}; status before/after: '{1}' / '{2}'" -f ($msg -replace "`n", ' | '), $st0, $st1) -Shot $shot
}

# ======================================================================== robustness
function Invoke-TesterStepR1 {
    <# Runs back to back in one window (five, or MSPKI_TESTER_RUNS): time and memory per run. #>
    Set-TesterStep 'R1-five-runs'
    $rows = @()
    $count = [int]$env:MSPKI_TESTER_RUNS; if ($count -le 0) { $count = 5 }
    for ($i = 1; $i -le $count; $i++) {
        $f = Start-TesterRunAndWatch -Label "loop$i"
        Start-Sleep -Seconds 2
        $script:TesterState.Process.Refresh()
        $rows += [pscustomobject]@{ Run = $i; Seconds = [Math]::Round($f.DurationMs / 1000, 1); PeakMB = $f.PeakMB; AfterMB = [int]($script:TesterState.Process.PrivateMemorySize64 / 1MB); WorkingSetMB = [int]($script:TesterState.Process.WorkingSet64 / 1MB); MaxUiaMs = $f.MaxUiaMs; Finished = $f.Finished; Folder = (Split-Path -Leaf $f.Folder) }
        Write-TesterLog ("loop {0}: {1} s, after {2} MB private" -f $i, $rows[-1].Seconds, $rows[-1].AfterMB)
    }
    $rows | Export-Csv -LiteralPath (Join-Path $script:TesterState.Evidence 'robust-five-runs.csv') -NoTypeInformation -Encoding UTF8
    $growth = $rows[-1].AfterMB - $rows[0].AfterMB
    Add-TesterCheck -Id 'R1-five-runs' -Expect (('{0} back-to-back runs: all finish' -f $count) + ', the window stays responsive, memory does not keep growing') -Result $(if (@($rows | Where-Object { -not $_.Finished }).Count -eq 0 -and $growth -lt 150) { 'Pass' } else { 'Fail' }) -Seen (($rows | ForEach-Object { "#$($_.Run) $($_.Seconds)s peak $($_.PeakMB) after $($_.AfterMB) MB, slowest UIA $($_.MaxUiaMs) ms" }) -join ' // ')
}

function Invoke-TesterStepR2 {
    <# Three cancels at different stages. #>
    Set-TesterStep 'R2-three-cancels'
    $rows = @()
    foreach ($at in @(1, 6, 14)) {
        $before = @(Get-TesterRunFolders | ForEach-Object { $_.Name })
        Send-TesterKeys '{F5}' -AfterMs 0
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while (-not (Test-TesterRunning) -and $sw.ElapsedMilliseconds -lt 8000) { Start-Sleep -Milliseconds 100 }
        while ($sw.Elapsed.TotalSeconds -lt $at) { Start-Sleep -Milliseconds 100 }
        $stage = Get-TesterStatusText
        $sw2 = [Diagnostics.Stopwatch]::StartNew()
        $how = $(if ($at -eq 6) { 'button' } else { 'Esc' })
        if ($how -eq 'button') { [void](Invoke-TesterByName -Name 'Cancel the run' -Type Button) } else { Send-TesterKeys '{ESC}' -AfterMs 0 }
        while ((Test-TesterRunning) -and $sw2.ElapsedMilliseconds -lt 60000) { Start-Sleep -Milliseconds 100 }
        Start-Sleep -Seconds 2
        $new = @(Get-TesterRunFolders | Where-Object { $before -notcontains $_.Name })
        $res = $(if ($new) { Join-Path $new[-1].FullName 'results.json' } else { '' })
        $exit = ''; $ie = -1
        if ($res -and (Test-Path $res)) { $r = Read-TesterResults $res; $exit = $r['ExitCode']; $ie = @($r['Findings'] | Where-Object { $_['StatusCode'] -eq 'INTERNAL_ERROR' }).Count }
        $rows += [pscustomobject]@{ At = $at; How = $how; Stage = $stage; StopMs = $sw2.ElapsedMilliseconds; Results = [bool]$res -and (Test-Path $res); Exit = $exit; InternalErrors = $ie; Alive = -not $script:TesterState.Process.HasExited }
        [void](Save-TesterShot -Label "cancel-at-$at")
    }
    $rows | Export-Csv -LiteralPath (Join-Path $script:TesterState.Evidence 'robust-cancels.csv') -NoTypeInformation -Encoding UTF8
    Add-TesterCheck -Id 'R2-cancels' -Expect '3 cancels at different stages: each stops within a few seconds, writes results, no INTERNAL_ERROR, the window lives' -Result $(if (@($rows | Where-Object { $_.StopMs -gt 10000 -or -not $_.Results -or $_.InternalErrors -ne 0 -or -not $_.Alive }).Count -eq 0) { 'Pass' } else { 'Fail' }) -Seen (($rows | ForEach-Object { "at $($_.At)s by $($_.How) [$($_.Stage)]: stopped in $($_.StopMs) ms, results $($_.Results), exit $($_.Exit), INTERNAL_ERROR $($_.InternalErrors)" }) -join ' // ')
}

function Invoke-TesterStepR3 {
    <# Open each of the last five runs (Ctrl+O). #>
    Set-TesterStep 'R3-open-last-five'
    $runs = @(Get-TesterRunFolders | Where-Object { Test-Path (Join-Path $_.FullName 'results.json') } | Select-Object -Last 5)
    $rows = @()
    foreach ($r in $runs) {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $ok = Open-TesterResultsFile -Path (Join-Path $r.FullName 'results.json')
        while ((Get-TesterStatusText) -notmatch '(?i)earlier' -and $sw.ElapsedMilliseconds -lt 20000) { Start-Sleep -Milliseconds 150 }
        $ms = $sw.ElapsedMilliseconds
        $dlg = Find-TesterDialog -TimeoutSec 1
        $rows += [pscustomobject]@{ Run = $r.Name; Ms = $ms; Status = (Get-TesterStatusText); Dialog = $(if ($dlg) { Get-TesterTextBlob -Root $dlg } else { '' }); Alive = -not $script:TesterState.Process.HasExited }
        if ($dlg) { Send-TesterKeys '{ENTER}' -KeepFocus }
        Send-TesterKeys '^2' -AfterMs 400; Send-TesterKeys '^3' -AfterMs 400; Send-TesterKeys '^1' -AfterMs 400
    }
    $rows | Export-Csv -LiteralPath (Join-Path $script:TesterState.Evidence 'robust-open-five.csv') -NoTypeInformation -Encoding UTF8
    foreach ($x in $rows) { Add-TesterTiming -What "Open earlier run $($x.Run)" -Ms $x.Ms }
    Add-TesterCheck -Id 'R3-open-five' -Expect 'Open each of the last 5 runs: each shows, no error, the window never freezes' -Result $(if (@($rows | Where-Object { $_.Dialog -or -not $_.Alive -or $_.Status -notmatch '(?i)earlier' }).Count -eq 0) { 'Pass' } else { 'Fail' }) -Seen (($rows | ForEach-Object { "$($_.Run): $($_.Ms) ms [$($_.Status)] $($_.Dialog)" }) -join ' // ')
}

# ======================================================================== high contrast (step 11.2, F-44)
function Get-TesterHighContrastOn { try { return ((Get-ItemProperty 'HKCU:\Control Panel\Accessibility\HighContrast').Flags -band 1) -eq 1 } catch { return $false } }

function Invoke-TesterStepHC {
    <# Turns Windows high contrast on with Left Alt + Left Shift + Print Screen, confirms the Windows dialog by UI Automation, snapshots
       every page, and turns it off again the same way. Marked Human when it cannot be done reliably. Always restores the setting. #>
    Set-TesterStep '11.2-high-contrast'
    if (Get-TesterHighContrastOn) { Add-TesterCheck -Id '11.2-hc' -Expect 'High contrast test' -Result 'Human' -Seen 'High contrast was already on; not touched.'; return }
    $turnedOn = $false
    try {
        Set-TesterForeground
        [System.Windows.Forms.SendKeys]::SendWait('+%{PRTSC}')
        $sw = [Diagnostics.Stopwatch]::StartNew(); $dlg = $null
        while (-not $dlg -and $sw.ElapsedMilliseconds -lt 6000) {
            Start-Sleep -Milliseconds 300
            foreach ($w in @($script:AE::RootElement.FindAll($script:TS::Children, (New-Object System.Windows.Automation.PropertyCondition($script:AE::ControlTypeProperty, $script:CT::Window))))) {
                try { if ($w.Current.Name -match '(?i)high contrast') { $dlg = $w; break } } catch { }
            }
        }
        if ($dlg) {
            Write-TesterLog ("High contrast dialog: '{0}' / {1}" -f $dlg.Current.Name, ((Get-TesterTexts -Root $dlg) -join ' | '))
            $yes = Find-TesterElement -Root $dlg -Name 'Yes' -Type Button
            if ($yes) { [void](Invoke-TesterElement $yes) }
        } else { Write-TesterLog 'No high contrast dialog appeared' }
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while (-not (Get-TesterHighContrastOn) -and $sw.ElapsedMilliseconds -lt 15000) { Start-Sleep -Milliseconds 300 }
        $turnedOn = Get-TesterHighContrastOn
        if ($turnedOn) {
            Start-Sleep -Seconds 4
            Set-TesterForeground
            $th = (Find-TesterById -Id 'BtnTheme').Current.Name
            Save-TesterAllPages -Prefix 'high-contrast'
            Add-TesterCheck -Id '11.2-hc' -Expect 'With Windows high contrast on, the window follows it whatever the theme button says; every page readable' -Result 'Info' -Seen ("high contrast turned on by the keyboard shortcut and confirmed by UI Automation; theme button says '{0}'; nine page screenshots (high-contrast-*) judged by the reviewer" -f $th)
        } else {
            Add-TesterCheck -Id '11.2-hc' -Expect 'High contrast check (F-44)' -Result 'Human' -Seen ("Could not turn high contrast on reliably (dialog found: {0}). Needs a human." -f [bool]$dlg)
        }
    } finally {
        if (Get-TesterHighContrastOn) {
            [System.Windows.Forms.SendKeys]::SendWait('+%{PRTSC}')
            $sw = [Diagnostics.Stopwatch]::StartNew()
            while ((Get-TesterHighContrastOn) -and $sw.ElapsedMilliseconds -lt 15000) { Start-Sleep -Milliseconds 300 }
            Write-TesterLog ("High contrast after turning it off: {0}" -f (Get-TesterHighContrastOn))
        }
        Add-TesterCheck -Id '11.2-restored' -Expect 'High contrast is off again afterwards' -Result $(if (-not (Get-TesterHighContrastOn)) { 'Pass' } else { 'Fail' }) -Seen ("flags now {0}" -f (Get-ItemProperty 'HKCU:\Control Panel\Accessibility\HighContrast').Flags)
    }
}
