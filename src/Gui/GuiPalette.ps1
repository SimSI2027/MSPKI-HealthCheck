# Command palette (Ctrl+K, GX4): one search box that reaches every page, every command of the command bar, every object by name and every
# finding by text. Pure data helpers: the window (GuiApp.ps1) builds the index when results arrive and asks Find-MspkiGuiPaletteItem on
# every key press. An item's Action is a plain key ("page:<n>", "cmd:<name>", "ent:<id>", "finding:<id>") that the window maps to one
# of its own functions; nothing typed into the box is ever run.

$script:MspkiGuiPaletteKindOrder = @{ Command = 0; Page = 1; Object = 2; Finding = 3 }

function New-MspkiGuiPaletteEntry {
    <#
    .SYNOPSIS
    One palette item. Search is the lower-case text that is matched; Title is matched first.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Kind, [Parameter(Mandatory = $true)][string]$Title, [string]$Detail = '', [string]$Glyph = '',
        [Parameter(Mandatory = $true)][string]$Action, [string]$Shortcut = '', [string]$Extra = '', $Pill = $null, [int]$Seq = 0, [string]$MatchTitle = '', [string[]]$MatchAlso = @(), [int]$Boost = 1)
    # MatchTitle (FIX-3 B4): the words the title is ranked by, when the title wraps a name ("Template <name>", "<CA>: what it serves");
    # MatchAlso: other names it is ranked by as well (a template's own name beside its display name).
    # Boost 0 ranks an entry before entries of the same kind and score with Boost 1 (the page's own CA or template before generic objects).
    $kindText = @{ Command = 'Command'; Page = 'Page'; Finding = 'Finding'; Object = 'Object' }[$Kind]
    return [pscustomobject][ordered]@{
        Kind = $Kind; KindText = $kindText; Title = $Title; Detail = $Detail; Glyph = $Glyph; Action = $Action; Shortcut = $Shortcut
        HasShortcut = [bool]$Shortcut; Pill = $Pill; HasPill = ($null -ne $Pill)
        TitleLower = $(if ($MatchTitle) { $MatchTitle.ToLowerInvariant() } else { $Title.ToLowerInvariant() }); Search = (@($Title, $Detail, $Extra) -join ' ').ToLowerInvariant()
        KindOrder = [int]$script:MspkiGuiPaletteKindOrder[$Kind]; Seq = $Seq; Boost = $Boost; MatchAlso = @($MatchAlso | Where-Object { $_ } | ForEach-Object { ([string]$_).ToLowerInvariant() })
        AutomationName = ('{0}: {1}' -f $kindText, $Title)
    }
}

function Get-MspkiGuiPageList {
    <#
    .SYNOPSIS
    The pages of the window IN THE ORDER OF THE NAVIGATION PANE, in one table: the navigation tooltips, the palette and the key handler
    all read it, so a shortcut can never point at another page than the one the eye sees (GUI-1; docs/GUI-DESIGN.md section 11.2).
    Tab is the page's name in the window, Index its fixed page index ("page:<n>"), Position its place in the navigation (1-based).
    Ctrl+1 to Ctrl+9 open positions 1 to 9. The two planning pages, which stand apart from the health check, have a letter (MIG-GUI, owner
    decision): Ctrl+Shift+Q opens Quantum Readiness and Ctrl+Shift+M opens Plan a migration. Learn is F1. Ctrl+0 fits the map.
    #>
    [CmdletBinding()]
    param()
    $pages = @(
        @('TabSummary', 0, 'Overview', 'Score, what to do next and the discovery map', 0xE80F),
        @('TabFindings', 1, 'Findings', 'Every check result with its sources and evidence', 0xE8FD),
        @('TabPki', 9, 'CAs and templates', 'Every CA under its root, which templates each CA serves, and what each CA has issued', 0xEB95),
        @('TabMap', 2, 'Discovery map', 'What the run found, as a map or a tree', 0xE81E),
        @('TabTimeline', 3, 'Timeline', 'When CA certificates and CRLs run out, and the certificate chains', 0xE787),
        @('TabObjects', 4, 'Objects', 'Everything the run found, by type', 0xE8A9),
        @('TabServices', 5, 'PKI services', 'CAs, web enrollment, OCSP, NDES, CEP/CES', 0xE968),
        @('TabHistory', 6, 'History', 'Earlier runs, the score over time, and what changed between two runs', 0xE81C),
        @('TabLog', 7, 'Run log', 'What the run did, step by step', 0xE9D5),
        @('TabQuantum', 10, 'Quantum Readiness', 'How ready this PKI is for post-quantum cryptography: the stage, the 2030 and 2035 timeline, the hierarchies and the inventory', 0xEA18),
        @('TabMigration', 11, 'Plan a migration', 'Choose a PKI server and see whether it can be moved, what depends on it and how to move it, step by step. It plans and never acts', 0xE8AB),
        @('TabLearn', 8, 'Learn', 'What the objects and words of this window mean: concept cards and the glossary', 0xE7BE)
    )
    $pos = 0
    return @(foreach ($p in $pages) {
        $pos++
        [pscustomobject][ordered]@{
            Tab = [string]$p[0]; Index = [int]$p[1]; Position = $pos; Title = [string]$p[2]; Detail = [string]$p[3]; Glyph = [string][char][int]$p[4]
            # Ctrl+0 fits the map, so the places after the ninth have a letter: Q and M with Ctrl+Shift. Learn is F1 wherever it stands.
            Shortcut = $(if ($pos -le 9) { 'Ctrl+{0}' -f $pos } elseif ($p[0] -eq 'TabLearn') { 'F1' } elseif ($p[0] -eq 'TabQuantum') { 'Ctrl+Shift+Q' } elseif ($p[0] -eq 'TabMigration') { 'Ctrl+Shift+M' } else { '' })
            Keys = $(if ($pos -le 9) { @(('D{0}' -f $pos), ('NumPad{0}' -f $pos)) } else { @() })
        }
    })
}

function Get-MspkiGuiPalettePage {
    <#
    .SYNOPSIS
    The pages of the window as palette items, in navigation order, each with the shortcut of its place (Ctrl+1..9; Learn is F1).
    #>
    [CmdletBinding()]
    param()
    return @(foreach ($p in (Get-MspkiGuiPageList)) {
        New-MspkiGuiPaletteEntry -Kind Page -Title ('Go to ' + $p.Title) -Detail $p.Detail -Glyph $p.Glyph -Action ('page:{0}' -f $p.Index) -Shortcut $p.Shortcut -Extra $p.Title -Seq ([int]$p.Position - 1)
    })
}

function Get-MspkiGuiPaletteCommand {
    <#
    .SYNOPSIS
    The commands of the window as palette items. Available says which ones can run now (a hashtable name -> bool, from the window's
    buttons); a command that is not available is left out, so the palette never offers something that does nothing.
    #>
    [CmdletBinding()]
    param([hashtable]$Available = @{})
    $all = @(
        @('run', 'Run health check', 'Start a new read-only run with the current options', [char]0xE768, 'F5', 'start scan check'),
        @('fixfindings', 'Show findings with a fix script', 'The Findings page with only the findings that have a script for a cause this run confirmed: read it, copy it and run it yourself', [char]0xE90F, '', 'fix script repair remediation remedy copy proven'),
        @('cancel', 'Cancel the run', 'Stop the run that is going on; what was found so far is kept', [char]0xE711, 'Esc', 'stop abort'),
        @('open', 'Open results...', 'Show an earlier run from its results.json', [char]0xE8E5, 'Ctrl+O', 'load file earlier'),
        @('report', 'Open the HTML report', 'The report of the run on show, in the browser', [char]0xE774, '', 'html browser'),
        @('folder', 'Open the output folder', 'The folder with the run''s files', [char]0xE838, '', 'explorer files'),
        @('export', 'Export the filtered findings', 'Write the findings that match the filters to a CSV file under the output folder', [char]0xE896, '', 'csv save'),
        @('actions', 'Show all actions', 'Every "What to do next" action, most urgent first', [char]0xE762, '', 'what to do next todo'),
        @('score', 'How is this scored?', 'The health score in plain words', [char]0xE9CE, '', 'score explain help'),
        @('options', 'Show the run options', 'Timeout, network checks, proxy, NDES admin probe, issued certificates', [char]0xE713, '', 'settings timeout proxy issued certificates opt-in'),
        @('pkihier', 'Show the CA hierarchy', 'CAs and templates: every CA under the CA that signed it, one block per root', [char]0xE8A4, '', 'hierarchy root offline subordinate issuing tree chain cas'),
        @('pkitpl', 'Show which CA publishes which template', 'CAs and templates: the template and CA matrix, with what Active Directory and each CA say', [char]0xE8A5, '', 'matrix templates published disagree enroll autoenroll'),
        @('pkiissued', 'Show the issued certificates', 'CAs and templates: what each CA has issued, what expires soon and the top requesters', [char]0xE7C3, '', 'issued certificates expiring requester database inventory'),
        @('watchlist', 'Show the watch-list', 'CAs and templates: the addresses you list yourself, the certificate each presents and when it expires', [char]0xE7B3, '', 'watch list address certificate expiry tls https server device monitor add remove check again'),
        @('localcerts', 'Show this computer''s certificates', 'CAs and templates: the certificates on this computer that come from this forest''s PKI', [char]0xE7F8, '', 'local machine user personal store my certificates this computer'),
        @('thresholds', 'Change the thresholds', 'When a CA certificate or a CRL is close enough to its end to warn; for the runs of this window', [char]0xE9D9, '', 'threshold warning critical days percent expiry crl options settings'),
        @('runthresholds', 'Show the thresholds this run used', 'The warning and critical values of the run on show, to read', [char]0xE9D9, '', 'threshold warning critical days percent run parameters'),
        @('rights', 'Which right unlocks which check', 'What each check needs to read, who has it by default, and what happened in this run', [char]0xE72E, '', 'rights permissions access administrator normal user needs unlock coverage why not read'),
        @('pkiexport', 'Export the template matrix', 'Write the templates on show, with one column per CA, to a CSV file in the run''s folder', [char]0xE896, '', 'csv save templates matrix'),
        @('pkiissuedexport', 'Export the issued certificates on show', 'Write the certificates that match the search and filters to a CSV file in the run''s folder', [char]0xE896, '', 'csv save issued certificates'),
        @('mapfit', 'Fit the map to the window', 'Show the whole Discovery map', [char]0xE9A6, 'Ctrl+0', 'zoom discovery map whole'),
        @('mapproblems', 'Show only problems on the map', 'Failing, warning and could-not-check objects with the path to them', [char]0xE7BA, '', 'discovery map filter failing broken'),
        @('mapreplay', 'Replay discovery', 'Play the discovery of this run again on the map', [char]0xE768, '', 'animation discovery map build'),
        @('tlcerts', 'Show when the CA certificates expire', 'The Timeline page: every CA certificate generation on a time axis', [char]0xEB95, '', 'timeline expiry renew lifetime generation'),
        @('tlcrls', 'Show the CRL heartbeat', 'The Timeline page: when each CRL was published, is due and runs out, and the copy at every address', [char]0xEA41, '', 'timeline crl next update overlap expired revocation'),
        @('tlchain', 'Show the certificate chain', 'From a CA certificate up to its root, with the result of every AIA and CDP address', [char]0xE71B, '', 'chain path aia cdp issuer trust'),
        @('mapexport', 'Export the map as an image', 'Save the whole Discovery map as a PNG in the run''s output folder', [char]0xEB9F, '', 'png picture save discovery map'),
        @('histprev', 'Compare with the run before', 'The History page: what changed since the run before the one on show', [char]0xE81C, '', 'history compare changed difference previous last time trend'),
        @('histrefresh', 'Read the list of earlier runs again', 'The History page: every run saved in the output folder', [char]0xE72C, '', 'history refresh runs reload'),
        @('migchoose', 'Plan a migration: choose a server', 'The PKI servers of this run, with their roles and a reason to move them when the run read one', [char]0xE8AB, '', 'migrate migration move replace server ca planner plan choose retire decommission new server'),
        @('miganswer', 'Plan a migration: the answer', 'Whether the server can be moved, how hard it is, what you need before you start and what was not read', [char]0xE8AB, '', 'migrate migration verdict ready blocker prerequisite risk complexity rights before you start'),
        @('migdepends', 'Plan a migration: what depends on the server', 'Every object the move touches, now, during the cutover and after, as a list', [char]0xE8AB, '', 'migrate migration depends dependencies addresses aliases coexistence keep answering'),
        @('migmap', 'Show the Migration view of the map', 'The plan on the Discovery map: the same objects now, during the cutover and after', [char]0xE81E, '', 'migrate migration map view now during cutover after order'),
        @('migrunbook', 'Plan a migration: the runbook', 'The steps of the move, phase by phase: where, as whom, why, the command, the check and the way back', [char]0xE8AB, '', 'migrate migration runbook steps phases cutover rollback copy step command'),
        @('migprove', 'Plan a migration: before and after', 'Compare the run made before the move with the run on show', [char]0xE8AB, '', 'migrate migration compare before after prove validate same changed'),
        @('migexport', 'Export the migration plan', 'Write the plan on show as Markdown, HTML and JSON into the run''s output folder', [char]0xEDE1, '', 'migrate migration export markdown html json save plan'),
        @('copylog', 'Copy the run log', 'Every line of the run log, to the clipboard', [char]0xE8C8, '', 'clipboard'),
        @('execsummary', 'Executive summary', 'One printable page: score, areas, the first three actions, what was not checked', [char]0xE749, '', 'print report manager audit pdf one page'),
        @('learnpath', 'Open the learning path', 'Learn: seven short stops about PKI, with your own PKI as the example when a run is on show', [char]0xE7BE, '', 'learn path course lesson student teach beginner new introduction what is a ca crl trust enrol quantum move'),
        @('tour', 'Take the tour', 'Five stops on the Overview: the score, what to do next, the map, what exists, Ctrl+K', [char]0xE7BE, '', 'help start new introduction guide'),
        @('keys', 'Keys of this window', 'Every key of the window in one list', [char]0xE765, 'Shift+F1', 'keyboard shortcut shortcuts hotkey hotkeys key help accelerator'),
        @('about', 'About: version, commit and run date', 'Which build this is and which run is on show; copied to the clipboard for your report', [char]0xE946, '', 'version build commit release info help report'),
        @('explain', 'Explain mode on or off', 'Underline the PKI terms and say what each one means when you point at it', [char]0xE736, '', 'glossary help terms meaning define what is'),
        @('themeauto', 'Theme: follow Windows', 'Light or dark as Windows is set; high contrast always wins', [char]0xE7F4, '', 'appearance colour color mode system'),
        @('themelight', 'Theme: light', 'Light background', [char]0xE706, '', 'appearance colour color mode'),
        @('themedark', 'Theme: dark', 'Dark background', [char]0xE708, '', 'appearance colour color mode night')
    )
    $i = 0
    return @(foreach ($c in $all) {
        $i++
        if ($Available.ContainsKey($c[0]) -and -not $Available[$c[0]]) { continue }
        New-MspkiGuiPaletteEntry -Kind Command -Title $c[1] -Detail $c[2] -Glyph ([string]$c[3]) -Action ('cmd:' + $c[0]) -Shortcut $c[4] -Extra $c[5] -Seq $i
    })
}

function Get-MspkiGuiPaletteIndex {
    <#
    .SYNOPSIS
    The searchable items of a run: one per finding (by id, status, category, target and message) and one per object (by name and type).
    Built once when results arrive.
    #>
    [CmdletBinding()]
    param($Rows = @(), $ObjRows = @())
    $list = New-Object 'System.Collections.Generic.List[object]'
    foreach ($r in @($Rows)) {
        if ($null -eq $r) { continue }
        # D-11 / D-12 / D-42: the shared finding title (readable name and where the copy was read) tells findings apart; the message and id
        # go underneath, joined with a middle dot. The glyph is the finding's status glyph (D-16), never a command's.
        $title = [string]$r.Title
        if (-not $title) { $title = [string]$r.Message }
        if (-not $title) { $title = [string]$r.Id }
        $detail = (@([string]$r.Message, [string]$r.Id) | Where-Object { $_ }) -join (' ' + [string][char]0x00B7 + ' ')
        $fg = [string][char]0xE8FD; if ($null -ne $r.StatusPill -and $r.StatusPill.Glyph) { $fg = [string]$r.StatusPill.Glyph }
        # B-16: the title of its "What to do next" action (the diagnosis topic) finds the finding too.
        $extra = [string]$r.SearchText
        $f = $r.PSObject.Properties['Finding']
        $dt = ''
        if ($null -ne $f -and $null -ne $f.Value) {
            $fv = $f.Value
            if ($null -ne $fv.PSObject.Properties['Diagnosis'] -and $null -ne $fv.Diagnosis -and $fv.Diagnosis.Title) { $dt = [string]$fv.Diagnosis.Title }
            elseif (@('Pass', 'Information', 'NotApplicable') -notcontains [string]$fv.Status) { try { $d = Get-MspkiFindingDiagnosis -Finding $fv; if ($null -ne $d) { $dt = [string]$d.Title } } catch { $dt = '' } }
        }
        if ($dt) { $extra += ' ' + $dt.ToLowerInvariant() }
        $list.Add((New-MspkiGuiPaletteEntry -Kind Finding -Title $title -Detail $detail -Glyph $fg -Action ('finding:' + [string]$r.Id) -Extra $extra -Pill $r.StatusPill -Seq (100000 - [int]$r.StatusRank)))
    }
    foreach ($o in @($ObjRows)) {
        if ($null -eq $o) { continue }
        $list.Add((New-MspkiGuiPaletteEntry -Kind Object -Title (Get-MspkiGuiReadableName -Name ([string]$o.Name)) -Detail ([string]$o.TypeText) -Glyph ([string]$o.Glyph) -Action ('ent:' + [string]$o.Id) -Extra ([string]$o.SearchText) -Seq ([int]$o.TypeOrder)))
    }
    return , $list.ToArray()
}

function Get-MspkiGuiPaletteHome {
    <#
    .SYNOPSIS
    The page (or pages) a palette entry belongs to, from its action: a finding and its fix script belong to Findings, an object to Objects
    and to the Discovery map, a CA or a template of the "CAs and templates" page to that page, and a command to the page it works on.
    A command of the whole window (Run, Open results, the theme) and a page entry belong to no page: nothing is returned.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Action = '')
    if ($Action.StartsWith('finding:') -or $Action.StartsWith('fix:')) { return 'TabFindings' }
    if ($Action.StartsWith('ent:')) { return @('TabObjects', 'TabMap') }
    if ($Action.StartsWith('pki:')) { return 'TabPki' }
    if ($Action.StartsWith('cmd:')) {
        $c = $Action.Substring(4)
        if ($c.StartsWith('pki')) { return 'TabPki' }
        if ($c.StartsWith('map')) { return 'TabMap' }
        if ($c.StartsWith('tl')) { return 'TabTimeline' }
        if ($c.StartsWith('hist')) { return 'TabHistory' }
        if ($c -eq 'copylog') { return 'TabLog' }
        if ($c -eq 'export' -or $c -eq 'fixfindings') { return 'TabFindings' }
    }
    return
}

function Find-MspkiGuiPaletteItem {
    <#
    .SYNOPSIS
    The items that match a query, best first, at most Max. Every word of the query must appear; a title that starts with the query ranks
    first, then a word of the title that starts with it, then a match anywhere. An empty query gives the commands and the pages.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Query = "", $Fixed = @(), $Items = @(), [int]$Max = 200, [string]$Page = '')
    # -Page (GUI-2 C4): the page the palette was opened on. Among equally good matches its own entries come first (a finding on Findings,
    # an object on Objects and on the map, a CA or template on CAs and templates); a better match still wins. Before anything is typed
    # the page's own commands open the list.
    $q = ($Query.Trim() -replace '\s+', ' ').ToLowerInvariant()
    if (-not $q) {
        $base = @($Fixed | Sort-Object KindOrder, Seq)
        if ($Page) {
            $own = @($base | Where-Object { @(Get-MspkiGuiPaletteHome -Action ([string]$_.Action)) -contains $Page })
            if ($own.Count -gt 0) { $base = @($own) + @($base | Where-Object { @(Get-MspkiGuiPaletteHome -Action ([string]$_.Action)) -notcontains $Page }) }
        }
        return @($base | Select-Object -First $Max)
    }
    $words = $q.Split(' ')
    $hits = New-Object 'System.Collections.Generic.List[object]'
    foreach ($set in @($Fixed, $Items)) {
        foreach ($it in @($set)) {
            if ($null -eq $it) { continue }
            $s = [string]$it.Search
            $ok = $true
            foreach ($w in $words) { if ($s.IndexOf($w, [System.StringComparison]::Ordinal) -lt 0) { $ok = $false; break } }
            if (-not $ok) { continue }
            $t = [string]$it.TitleLower
            $score = 3
            # FIX-3 B4: an entry may be ranked by more than one name (a template by its display name and its own name): the best counts.
            $alts = @($t); if ($null -ne $it.PSObject.Properties['MatchAlso']) { $alts += @($it.MatchAlso) }
            foreach ($a in $alts) {
                $a = [string]$a; $sc = 3
                if ($a.StartsWith($q, [System.StringComparison]::Ordinal) -or $a.StartsWith('go to ' + $q, [System.StringComparison]::Ordinal)) { $sc = 0 }
                # A page whose name holds the query as a whole word comes first ("map" means the map page, before the map commands).
                elseif ([string]$it.Kind -eq 'Page' -and (' ' + $a + ' ').Contains(' ' + $q + ' ')) { $sc = 0 }
                elseif ($a.IndexOf(' ' + $words[0], [System.StringComparison]::Ordinal) -ge 0) { $sc = 1 }
                elseif ($a.IndexOf($words[0], [System.StringComparison]::Ordinal) -ge 0) { $sc = 2 }
                if ($sc -lt $score) { $score = $sc }
            }
            $boost = 1; if ($null -ne $it.PSObject.Properties['Boost']) { $boost = [int]$it.Boost }
            # A command and a page are the window's own words and never rank behind an entry of the page ("run" is the run everywhere);
            # among objects and findings, the ones of the page on show come first.
            $away = 1
            if ([string]$it.Kind -eq 'Command' -or [string]$it.Kind -eq 'Page') { $away = 0 }
            elseif ($Page -and @(Get-MspkiGuiPaletteHome -Action ([string]$it.Action)) -contains $Page) { $away = 0 }
            $hits.Add([pscustomobject]@{ Score = $score; Away = $away; KindOrder = [int]$it.KindOrder; Boost = $boost; Seq = [int]$it.Seq; Len = $t.Length; Item = $it })
        }
    }
    return @($hits | Sort-Object Score, Away, KindOrder, Boost, Seq, Len | Select-Object -First $Max | ForEach-Object { $_.Item })
}
