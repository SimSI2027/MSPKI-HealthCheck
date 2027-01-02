# GX9 in the window: the Learn page (F1), Explain mode (dotted underline + plain-words tooltip on the terms a page shows), the
# first-run tour (five stops, offered once) and the small celebration of a healthy run. Data and rules come from GuiLearn.ps1.

$script:MspkiGuiExplainIndex = $null

function Get-MspkiGuiExplainIndex {
    # One case-sensitive pattern for the acronyms and one case-insensitive pattern for the other names, longest first, so a page of a few
    # hundred labels is looked up in a few milliseconds.
    if ($null -ne $script:MspkiGuiExplainIndex) { return $script:MspkiGuiExplainIndex }
    $map = @{}; $cs = New-Object System.Collections.ArrayList; $ci = New-Object System.Collections.ArrayList
    foreach ($t in @(Get-MspkiGuiGlossary)) {
        foreach ($name in @(@($t.Term) + @($t.Also))) {
            if (-not $name) { continue }
            $map[$name.ToLowerInvariant()] = $t
            if ($name -cmatch '^[A-Z]{2,6}s?$') { [void]$cs.Add($name) } else { [void]$ci.Add($name) }
        }
    }
    $alt = { param($list) (@($list | Sort-Object -Property Length -Descending | ForEach-Object { [regex]::Escape($_) }) -join '|') }
    $o = [System.Text.RegularExpressions.RegexOptions]::Compiled
    $script:MspkiGuiExplainIndex = @{
        Map = $map; Cache = @{}
        Cs = $(if ($cs.Count -gt 0) { New-Object System.Text.RegularExpressions.Regex(('(?<![\w-])(' + (& $alt $cs) + ')(?![\w-])'), $o) } else { $null })
        Ci = $(if ($ci.Count -gt 0) { New-Object System.Text.RegularExpressions.Regex(('(?<![\w-])(' + (& $alt $ci) + ')(?![\w-])'), ($o -bor [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) } else { $null })
    }
    return $script:MspkiGuiExplainIndex
}

function Find-MspkiGuiExplainEntry {
    # The glossary entry of a short label (at most 48 characters), from the fast index; $null when none.
    param([AllowEmptyString()][AllowNull()][string]$Text)
    if (-not $Text -or $Text.Length -gt 48) { return $null }
    $ix = Get-MspkiGuiExplainIndex
    if ($ix.Cache.ContainsKey($Text)) { return $ix.Cache[$Text] }
    # The first term in the label wins ("AIA over LDAP" is about AIA), as in Find-MspkiGuiGlossaryTerm. Everyday words ("3 findings",
    # "out of 100", "web host") are explained only when they are the whole label, so Explain mode underlines terms, not every line.
    $hit = $null; $at = [int]::MaxValue
    $quiet = @('finding', 'findings', 'score', 'out of 100', 'address', 'addresses', 'host', 'hosts', 'web host', 'copy', 'copies', 'group', 'groups', 'template', 'templates', 'compare', 'partial', 'overlap', 'valid until', 'as of')
    foreach ($rx in @($ix.Ci, $ix.Cs)) {
        if ($null -eq $rx) { continue }
        $m = $rx.Match($Text)
        if (-not $m.Success) { continue }
        $w = $m.Value.ToLowerInvariant()
        if ($quiet -contains $w -and $Text.Trim().ToLowerInvariant() -ne $w) { continue }
        if ($m.Index -lt $at) { $hit = $ix.Map[$w]; $at = $m.Index }
    }
    $ix.Cache[$Text] = $hit
    return $hit
}

function Initialize-MspkiGuiLearn {
    <#
    .SYNOPSIS
    Fills the Learn page, reads the window settings (out\gui-settings.json) and wires Explain mode, the tour and their keys.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $g.Settings = Read-MspkiGuiSettings -OutputRoot ([string]$g.OutputRoot)
    $g.ExplainSaved = New-Object 'System.Collections.Generic.Dictionary[object,object]'
    $g.LearnItems = @(Get-MspkiGuiLearnItem -Concepts $script:MspkiGuiEntityType)
    $g.LearnList = New-Object 'System.Collections.ObjectModel.ObservableCollection[object]'
    foreach ($it in $g.LearnItems) { $g.LearnList.Add($it) }
    $ui.LearnList.ItemsSource = $g.LearnList
    $g.LearnView = [System.Windows.Data.CollectionViewSource]::GetDefaultView($g.LearnList)
    $g.LearnView.Filter = [System.Predicate[object]]{
        param($it)
        $q = [string]$script:MspkiGui.LearnQuery
        if (-not $q) { return $true }
        foreach ($w in @($q -split '\s+' | Where-Object { $_ })) { if ([string]$it.Search -notlike ('*' + $w + '*')) { return $false } }
        return $true
    }
    $ui.LearnList.Add_SelectionChanged({ $u = $script:MspkiGui.Ui; if ($null -ne $u.LearnList.SelectedItem) { $u.LearnDetail.DataContext = $u.LearnList.SelectedItem; if ($u.LearnPathPanel.Visibility -eq 'Visible') { Close-MspkiGuiLearningPath }; $u.LearnDetailScroll.ScrollToTop() } })
    $ui.FltLearn.Add_TextChanged({ Update-MspkiGuiLearnFilter })
    $ui.BtnLearnClear.Add_Click({ $script:MspkiGui.Ui.FltLearn.Text = '' })
    # GUI-10: the learning path. Choosing a term (above) brings the terms back.
    $ui.BtnLearnPath.Add_Click({ [void](Show-MspkiGuiLearningStop -Focus) })
    $ui.BtnLearnKeys.Add_Click({ [void](Open-MspkiGuiKeySheet) })
    $ui.BtnLearnPathClose.Add_Click({ Close-MspkiGuiLearningPath; [void]$script:MspkiGui.Ui.BtnLearnPath.Focus() })
    $ui.BtnLearnPathNext.Add_Click({ Step-MspkiGuiLearningPath -By 1 -Done })
    $ui.BtnLearnPathSkip.Add_Click({ Step-MspkiGuiLearningPath -By 1 })
    $ui.BtnLearnPathBack.Add_Click({ Step-MspkiGuiLearningPath -By -1 })
    $ui.BtnLearnPathShow.Add_Click({ Invoke-MspkiGuiLearningShow })
    $btnClick = [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent
    $ui.LearnPathSteps.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) try { $k = [string](& $script:MspkiGuiTagOf $e); if ($k) { [void](Show-MspkiGuiLearningStop -Key $k) } } catch { $null = $_ }; $e.Handled = $true })
    # A source copies its address (the window opens no browser).
    $ui.LearnPathSources.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) try { $u = [string](& $script:MspkiGuiTagOf $e); if ($u -match '^(?i)https://' -and (Set-MspkiGuiClipboard -Text $u)) { [void](Show-MspkiGuiToast -Text ('Address copied: {0}' -f $u) -Tone Info) } } catch { $null = $_ }; $e.Handled = $true })
    Update-MspkiGuiLearningCard
    Update-MspkiGuiLearnFilter
    $ui.TglExplain.IsChecked = [bool]$g.Settings.ExplainMode
    $ui.TglExplain.Add_Click({ Set-MspkiGuiExplainMode -On ([bool]$script:MspkiGui.Ui.TglExplain.IsChecked) })
    $ui.BtnTourNext.Add_Click({ Step-MspkiGuiTour -By 1 })
    $ui.BtnTourBack.Add_Click({ Step-MspkiGuiTour -By -1 })
    $ui.BtnTourSkip.Add_Click({ Stop-MspkiGuiTour })
    $ui.TourLayer.Add_PreviewKeyDown({
        param($s, $e)
        switch ([string]$e.Key) {
            'Escape' { Stop-MspkiGuiTour; $e.Handled = $true }
            'Right' { Step-MspkiGuiTour -By 1; $e.Handled = $true }
            'Left' { Step-MspkiGuiTour -By -1; $e.Handled = $true }
        }
    })
}

function Update-MspkiGuiLearnFilter {
    $g = $script:MspkiGui
    $ui = $g.Ui
    $before = [string]$g.LearnQuery
    $g.LearnQuery = ([string]$ui.FltLearn.Text).Trim().ToLowerInvariant()
    # B-14: with a search, the best matches come first: the exact term, then titles that start with it, then titles that contain it.
    if ($g.LearnQuery -ne $before) {
        $q = $g.LearnQuery
        $all = @($g.LearnItems)
        $ordered = $all
        if ($q) {
            $pos = @{}; for ($i = 0; $i -lt $all.Count; $i++) { $pos[[string]$all[$i].Key] = $i }
            $rank = { param($it) $t = ([string]$it.Title).ToLowerInvariant(); if ($t -eq $q) { 0 } elseif ($t.StartsWith($q)) { 1 } elseif ($t.Contains($q)) { 2 } else { 3 } }
            $ordered = @($all | Sort-Object @{ Expression = { & $rank $_ } }, @{ Expression = { $pos[[string]$_.Key] } })
        }
        $g.LearnList.Clear()
        foreach ($it in $ordered) { $g.LearnList.Add($it) }
    }
    $g.LearnView.Refresh()
    $n = @($ui.LearnList.Items).Count
    $ui.TxtLearnCount.Text = $(if ($g.LearnQuery) { '{0} of {1}' -f $n, (Format-MspkiGuiCount -Count @($g.LearnItems).Count -Singular 'item') } else { '{0} concept cards and {1} terms' -f @($g.LearnItems | Where-Object { $_.Kind -eq 'Concept' }).Count, @($g.LearnItems | Where-Object { $_.Kind -eq 'Term' }).Count })
    $ui.LearnEmpty.Visibility = $(if ($n -eq 0) { 'Visible' } else { 'Collapsed' })
    if ($n -gt 0 -and ($null -eq $ui.LearnList.SelectedItem -or -not $ui.LearnList.Items.Contains($ui.LearnList.SelectedItem))) { $ui.LearnList.SelectedIndex = 0 }
}

function Show-MspkiGuiLearnItem {
    <#
    .SYNOPSIS
    Opens the Learn page on one term or concept (by its title or key).
    #>
    [CmdletBinding()]
    param([string]$Name)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $ui.FltLearn.Text = ''
    Select-MspkiGuiTab -Index 8
    $it = @($g.LearnItems | Where-Object { $_.Title -eq $Name -or $_.Key -eq $Name }) | Select-Object -First 1
    if ($null -ne $it) { $ui.LearnList.SelectedItem = $it; $ui.LearnList.ScrollIntoView($it) }
}

function Set-MspkiGuiExplainMode {
    <#
    .SYNOPSIS
    Turns Explain mode on or off (kept in gui-settings.json) and decorates or restores the page on show.
    #>
    [CmdletBinding()]
    param([bool]$On)
    $g = $script:MspkiGui
    $g.Ui.TglExplain.IsChecked = $On
    $g.Settings.ExplainMode = $On
    [void](Save-MspkiGuiSettings -Settings $g.Settings -AllowedRoot ([string]$g.OutputRoot))
    Update-MspkiGuiExplain
    if ($On) { [void](Show-MspkiGuiToast -Title 'Explain mode is on' -Text 'Terms with a dotted underline say what they mean when you point at them or reach them with Tab; Enter opens the term on the Learn page (F1).' -Tone Info) }
}

function Find-MspkiGuiExplainTerm {
    <#
    .SYNOPSIS
    The glossary terms inside a sentence (B-10): each term once, at its first place, everyday words skipped, at most -Max, in text order.
    Returns { Index; Length; Entry }.
    #>
    param([AllowEmptyString()][AllowNull()][string]$Text, [int]$Max = 4)
    $out = New-Object System.Collections.ArrayList
    if (-not $Text) { return @() }
    $ix = Get-MspkiGuiExplainIndex
    $quiet = @('finding', 'findings', 'score', 'out of 100', 'address', 'addresses', 'host', 'hosts', 'web host', 'copy', 'copies', 'group', 'groups', 'template', 'templates', 'compare', 'partial', 'overlap', 'valid until', 'as of')
    $hits = New-Object System.Collections.ArrayList
    foreach ($rx in @($ix.Ci, $ix.Cs)) {
        if ($null -eq $rx) { continue }
        foreach ($m in $rx.Matches($Text)) {
            $w = $m.Value.ToLowerInvariant()
            if ($quiet -contains $w) { continue }
            [void]$hits.Add([pscustomobject]@{ Index = $m.Index; Length = $m.Length; Entry = $ix.Map[$w] })
        }
    }
    $seen = @{}; $end = -1
    foreach ($h in @($hits | Sort-Object Index, @{ Expression = { $_.Length }; Descending = $true })) {
        if ($null -eq $h.Entry -or $h.Index -lt $end) { continue }
        $k = [string]$h.Entry.Term
        if ($seen.ContainsKey($k)) { continue }
        $seen[$k] = $true; $end = $h.Index + $h.Length
        [void]$out.Add($h)
        if ($out.Count -ge $Max) { break }
    }
    return $out.ToArray()
}

function New-MspkiGuiExplainLink {
    # One explained term: a focusable inline with a dotted underline in the text colour, its meaning as tooltip and as the screen-reader help
    # text, and the tooltip opened when the keyboard reaches it (item 6: every explanation can be reached without a mouse).
    param([Parameter(Mandatory = $true)]$Owner, [Parameter(Mandatory = $true)][string]$Text, [Parameter(Mandatory = $true)]$Entry, $Decorations)
    $tip = Get-MspkiGuiExplainTip -Entry $Entry
    $h = New-Object System.Windows.Documents.Hyperlink
    [void]$h.Inlines.Add((New-Object System.Windows.Documents.Run($Text)))
    $h.TextDecorations = $Decorations
    $b = New-Object System.Windows.Data.Binding('Foreground'); $b.Source = $Owner
    [void]$h.SetBinding([System.Windows.Documents.TextElement]::ForegroundProperty, $b)
    $h.Cursor = [System.Windows.Input.Cursors]::Help
    # The tip is plain text until the keyboard reaches the term; then it becomes a ToolTip placed under its text (kept cheap: a page can hold hundreds).
    $h.ToolTip = $tip
    $h.Tag = [string]$Entry.Term
    [System.Windows.Automation.AutomationProperties]::SetName($h, $Text)
    [System.Windows.Automation.AutomationProperties]::SetHelpText($h, $tip)
    if ($null -eq $script:MspkiGuiExplainHandlers) {
        $script:MspkiGuiExplainHandlers = @{
            Focus = [System.Windows.Input.KeyboardFocusChangedEventHandler]{ param($s, $e)
                $t = $s.ToolTip
                if ($t -isnot [System.Windows.Controls.ToolTip]) { $t = New-Object System.Windows.Controls.ToolTip; $t.Content = [string]$s.ToolTip; $t.PlacementTarget = $s.Parent; $t.Placement = [System.Windows.Controls.Primitives.PlacementMode]::Bottom; $s.ToolTip = $t }
                $t.IsOpen = $true }
            Blur = [System.Windows.Input.KeyboardFocusChangedEventHandler]{ param($s, $e) if ($s.ToolTip -is [System.Windows.Controls.ToolTip]) { $s.ToolTip.IsOpen = $false } }
            Click = [System.Windows.RoutedEventHandler]{ param($s, $e) try { Show-MspkiGuiLearnItem -Name ([string]$s.Tag) } catch { $null = $_ }; $e.Handled = $true }
        }
    }
    $h.add_GotKeyboardFocus($script:MspkiGuiExplainHandlers.Focus)
    $h.add_LostKeyboardFocus($script:MspkiGuiExplainHandlers.Blur)
    # Enter on a focused term opens it on the Learn page (a click with the mouse does the same).
    $h.add_Click($script:MspkiGuiExplainHandlers.Click)
    return $h
}

function Update-MspkiGuiExplain {
    <#
    .SYNOPSIS
    Explain mode: the glossary terms of the page on show get a dotted underline and a plain-words tooltip, both in short labels and inside
    sentences (B-10), as focusable inlines whose tip opens when the keyboard reaches them (item 6); off, every text gets its own content,
    binding and tooltip back. Returns how many terms are explained.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.ExplainSaved) { return 0 }
    foreach ($k in @($g.ExplainSaved.Keys)) {
        $s = $g.ExplainSaved[$k]
        try {
            $k.Inlines.Clear()
            if ($null -ne $s.Binding) { [void]$k.SetBinding([System.Windows.Controls.TextBlock]::TextProperty, $s.Binding) } else { $k.Text = $s.Text }
            $k.ToolTip = $s.ToolTip; $k.Uid = ''
        }
        catch { $null = $_ }
    }
    $g.ExplainSaved.Clear()
    if (-not [bool]$ui.TglExplain.IsChecked) { $g.ExplainCount = 0; return 0 }
    $pen = New-Object System.Windows.Media.Pen($g.Window.FindResource('B.Accent'), 1)
    $pen.DashStyle = [System.Windows.Media.DashStyles]::Dot
    $dec = New-Object System.Windows.TextDecoration([System.Windows.TextDecorationLocation]::Underline, $pen, 1, [System.Windows.TextDecorationUnit]::FontRecommended, [System.Windows.TextDecorationUnit]::FontRecommended)
    $decs = New-Object System.Windows.TextDecorationCollection
    $decs.Add($dec)
    $roots = @($ui.Tabs, $ui.HdrContext) | Where-Object { $null -ne $_ }
    $stack = New-Object System.Collections.Stack
    foreach ($r in $roots) { $stack.Push($r) }
    $n = 0
    while ($stack.Count -gt 0) {
        $v = $stack.Pop()
        if ($v -is [System.Windows.Controls.TextBox] -or $v -is [System.Windows.Controls.Primitives.TextBoxBase]) { continue }
        if ($v -is [System.Windows.Controls.TextBlock]) {
            $text = [string]$v.Text
            # (A one-character text is an icon glyph: no glossary term is that short, so it is skipped before any matching.)
            if (-not $text -or $text.Length -lt 2 -or $text.Length -gt 600 -or -not $v.IsVisible -or $v.Inlines.Count -gt 1) { continue }
            $whole = Find-MspkiGuiExplainEntry -Text $text
            $terms = $(if ($null -ne $whole) { @([pscustomobject]@{ Index = 0; Length = $text.Length; Entry = $whole }) } else { @(Find-MspkiGuiExplainTerm -Text $text) })
            if ($terms.Count -eq 0) { continue }
            $g.ExplainSaved[$v] = [pscustomobject]@{ Text = $text; ToolTip = $v.ToolTip; Binding = [System.Windows.Data.BindingOperations]::GetBindingBase($v, [System.Windows.Controls.TextBlock]::TextProperty) }
            $v.Inlines.Clear()
            $at = 0
            foreach ($t in $terms) {
                if ($t.Index -gt $at) { [void]$v.Inlines.Add((New-Object System.Windows.Documents.Run($text.Substring($at, $t.Index - $at)))) }
                [void]$v.Inlines.Add((New-MspkiGuiExplainLink -Owner $v -Text $text.Substring($t.Index, $t.Length) -Entry $t.Entry -Decorations $decs))
                $at = $t.Index + $t.Length
                $n++
            }
            if ($at -lt $text.Length) { [void]$v.Inlines.Add((New-Object System.Windows.Documents.Run($text.Substring($at)))) }
            if ($null -ne $whole) { $v.ToolTip = Get-MspkiGuiExplainTip -Entry $whole }
            $v.Uid = 'explain'
            continue
        }
        $c = 0
        try { $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v) } catch { $c = 0 }
        for ($i = 0; $i -lt $c; $i++) { $stack.Push([System.Windows.Media.VisualTreeHelper]::GetChild($v, $i)) }
    }
    $g.ExplainCount = $n
    return $n
}

function Request-MspkiGuiExplainUpdate {
    # After a page change or new results: decorate once the page has its layout (background priority, never in the way of input).
    $g = $script:MspkiGui
    if ($null -eq $g -or $null -eq $g.Ui -or -not [bool]$g.Ui.TglExplain.IsChecked) { return }
    # A5-23: one pass per burst, and after the page-by-page build of new results (those steps run at Background priority; this one waits
    # until they are done), so terms that arrive later are explained too.
    if ($g.ExplainPending) { return }
    $g.ExplainPending = $true
    [void]$g.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::ContextIdle, [System.Action]{
            $script:MspkiGui.ExplainPending = $false
            # A term that holds the keyboard focus is not rebuilt under the reader (the focus and its open explanation would be lost);
            # the next page change or result refreshes the page.
            if ([System.Windows.Input.Keyboard]::FocusedElement -is [System.Windows.Documents.Hyperlink]) { return }
            try { [void](Update-MspkiGuiExplain) } catch { $null = $_ }
        })
}

function Start-MspkiGuiTour {
    <#
    .SYNOPSIS
    Shows the first-run tour on the Overview (five stops). It needs results on the Overview; otherwise it says so in a toast.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($ui.PanelResults.Visibility -ne 'Visible') { [void](Show-MspkiGuiToast -Title 'The tour needs results' -Text 'Run the health check or open an earlier run, then take the tour from Ctrl+K.' -Tone Info); return }
    Select-MspkiGuiTab -Index 0
    $g.TourStops = @(Get-MspkiGuiTourStop)
    $g.TourIndex = 0
    $ui.TourLayer.Visibility = 'Visible'
    Show-MspkiGuiTourStop
}

function Show-MspkiGuiTourStop {
    $g = $script:MspkiGui
    $ui = $g.Ui
    $stop = $g.TourStops[$g.TourIndex]
    $n = @($g.TourStops).Count
    $ui.TxtTourStep.Text = 'Tour {0} of {1}' -f ($g.TourIndex + 1), $n
    $ui.TxtTourTitle.Text = $stop.Title
    $ui.TxtTourText.Text = $stop.Text
    $ui.TxtTourNext.Text = $(if ($g.TourIndex -eq $n - 1) { 'Done' } else { 'Next' })
    $ui.BtnTourBack.Visibility = $(if ($g.TourIndex -eq 0) { 'Collapsed' } else { 'Visible' })
    $t = $ui[$stop.Target]
    if ($null -ne $t) { try { $t.BringIntoView() } catch { $null = $_ } }
    $g.Window.UpdateLayout()
    $lw = $ui.TourLayer.ActualWidth; $lh = $ui.TourLayer.ActualHeight
    if ($lw -le 0) { $lw = $g.Window.ActualWidth; $lh = $g.Window.ActualHeight }
    $x = 0.0; $y = 0.0; $w = 0.0; $h = 0.0
    if ($null -ne $t -and $t.IsVisible) {
        $p = $t.TranslatePoint((New-Object System.Windows.Point(0, 0)), $ui.TourLayer)
        $x = $p.X; $y = $p.Y; $w = [math]::Min($t.ActualWidth, $lw - $x - 8); $h = [math]::Min($t.ActualHeight, [math]::Max(40.0, $lh - $y - 8))
    }
    if ($w -gt 0) {
        $ui.TourRing.Visibility = 'Visible'
        [System.Windows.Controls.Canvas]::SetLeft($ui.TourRing, $x - 6); [System.Windows.Controls.Canvas]::SetTop($ui.TourRing, $y - 6)
        $ui.TourRing.Width = $w + 12; $ui.TourRing.Height = $h + 12
    }
    else { $ui.TourRing.Visibility = 'Collapsed' }
    # The card goes beside the target where there is room (right, then below, then above), always inside the window.
    $cw = 360.0; $ui.TourCard.UpdateLayout(); $ch = [math]::Max(160.0, $ui.TourCard.ActualHeight)
    $cx = $x + $w + 20; $cy = $y
    if ($cx + $cw -gt $lw - 16) { $cx = [math]::Max(16.0, [math]::Min($x, $lw - $cw - 16)); $cy = $y + $h + 20; if ($cy + $ch -gt $lh - 16) { $cy = $y - $ch - 20 } }
    $cy = [math]::Max(16.0, [math]::Min($cy, $lh - $ch - 16))
    [System.Windows.Controls.Canvas]::SetLeft($ui.TourCard, $cx); [System.Windows.Controls.Canvas]::SetTop($ui.TourCard, $cy)
    [void]$ui.BtnTourNext.Focus()
}

function Step-MspkiGuiTour {
    param([int]$By = 1)
    $g = $script:MspkiGui
    if ($null -eq $g.TourStops) { return }
    $i = [int]$g.TourIndex + $By
    if ($i -ge @($g.TourStops).Count) { Stop-MspkiGuiTour; return }
    if ($i -lt 0) { $i = 0 }
    $g.TourIndex = $i
    Show-MspkiGuiTourStop
}

function Stop-MspkiGuiTour {
    # Closing or finishing the tour marks it as done (it is offered once); Ctrl+K "Take the tour" shows it again.
    $g = $script:MspkiGui
    $g.Ui.TourLayer.Visibility = 'Collapsed'
    $g.TourStops = $null
    if (-not $g.Settings.TourDone) { $g.Settings.TourDone = $true; [void](Save-MspkiGuiSettings -Settings $g.Settings -AllowedRoot ([string]$g.OutputRoot)) }
    [void]$g.Ui.NavList.Focus()
}

function Request-MspkiGuiTourOffer {
    # The first time results are on the Overview, the tour is offered once, in a note at the heading with "Take the tour" (it never starts by itself).
    # Offered means done: Ctrl+K "Take the tour" shows it again at any time. Never during a snapshot.
    $g = $script:MspkiGui
    if ($null -eq $g.Settings -or $g.Settings.TourDone -or [bool]$g.SnapshotMode) { return }
    if (-not $g.Window.IsVisible) {
        # Results opened at start-up arrive before the window is on screen: offer once it is.
        if (-not $g.TourOfferPending) { $g.TourOfferPending = $true; $g.Window.Add_ContentRendered({ $script:MspkiGui.TourOfferPending = $false; Request-MspkiGuiTourOffer }) }
        return
    }
    # GUI-10: two ways in, on one line: the tour of the window (its five stops), and the learning path for someone who has never seen a CA.
    $shown = Show-MspkiGuiHeadNote -Kind Tour -Title 'New here?' -Text 'Five short stops show you around.' -Tone Info -ActionText 'Take the tour' -Action { Start-MspkiGuiTour } -SecondActionText 'Learning path' -SecondAction { Open-MspkiGuiLearningPath }
    if ($shown) { $g.Settings.TourDone = $true; [void](Save-MspkiGuiSettings -Settings $g.Settings -AllowedRoot ([string]$g.OutputRoot)) }
}

function Invoke-MspkiGuiCelebration {
    <#
    .SYNOPSIS
    Once per healthy live run: a short pulse of the score ring (nothing moves with reduced motion) and a toast that says what it means and
    what it does not mean. Returns whether it ran.
    #>
    [CmdletBinding()]
    param([string]$RunKey)
    $g = $script:MspkiGui
    if (-not (Test-MspkiGuiCelebrate -Score $g.Score -Health $(if ($null -ne $g.Summary) { $g.Summary.Health } else { $null }) -RunKey $RunKey -Settings $g.Settings)) { return $false }
    $g.Settings.Celebrated = @(@($g.Settings.Celebrated) + $RunKey)
    [void](Save-MspkiGuiSettings -Settings $g.Settings -AllowedRoot ([string]$g.OutputRoot))
    $ring = $g.Ui.ScoreRing
    if ($null -ne $ring -and -not (Test-MspkiGuiReducedMotion)) {
        $st = New-Object System.Windows.Media.ScaleTransform(1, 1)
        $ring.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
        $ring.RenderTransform = $st
        $a = New-Object System.Windows.Media.Animation.DoubleAnimation(1.0, 1.08, (New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds(260))))
        $a.AutoReverse = $true; $a.RepeatBehavior = New-Object System.Windows.Media.Animation.RepeatBehavior(2)
        $a.EasingFunction = New-Object System.Windows.Media.Animation.SineEase
        $st.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $a)
        $st.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $a)
    }
    $what = $(if ([bool]$g.Score.Partial) { 'Healthy as far as this account can see' } else { 'Everything checked is healthy' })
    [void](Show-MspkiGuiToast -Title $what -Text ('Score {0}. Nothing this run could check needs attention; what it could not check is listed under Discovery coverage.' -f $g.Score.Overall) -Tone Good)
    return $true
}

# ===== GUI-10: the learning path in Learn (its data and view model: GuiLearn.ps1). It reads the run on show and changes nothing. =====

function Get-MspkiGuiLearningModel {
    # The path for the run on show, with the progress kept in the settings. What the run says for the stops is read once per run.
    $g = $script:MspkiGui
    $data = $g.Data
    if ($null -eq $g.LearnFacts -or -not [object]::ReferenceEquals($g.LearnFactsFor, $data)) {
        $facts = @{}
        if ($null -ne $data) { try { $facts = Get-MspkiGuiLearningFact -Data $data } catch { $facts = @{} } }
        $g.LearnFacts = $facts; $g.LearnFactsFor = $data
    }
    return (Get-MspkiGuiLearningPath -Data $data -RunFacts $g.LearnFacts -Done @($g.Settings.LearnDone))
}

function Update-MspkiGuiLearningCard {
    # The line of the entry above the search says how far the path is. Without progress the window's own text stands and nothing is read.
    $g = $script:MspkiGui
    $ui = $g.Ui
    $p = $g.LearnPath
    if ($null -eq $p) { if (@($g.Settings.LearnDone).Count -eq 0) { return }; $p = Get-MspkiGuiLearningPath -Done @($g.Settings.LearnDone) }
    if (-not [string]$p.CardLine) { return }
    $ui.TxtLearnPathCard.Text = [string]$p.CardLine
    [System.Windows.Automation.AutomationProperties]::SetName($ui.BtnLearnPath, [string]$p.CardSay)
}

function Show-MspkiGuiLearningStop {
    <#
    .SYNOPSIS
    Shows one stop of the learning path in the card of the Learn page, in place of a term: the stop with -Key, the stop at -Index, or (with
    neither) the first stop that is not done. Returns false when the path could not be read.
    #>
    [CmdletBinding()]
    param([int]$Index = -1, [string]$Key = '', [switch]$Focus)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $p = Get-MspkiGuiLearningModel
    $g.LearnPath = $p
    $n = @($p.Stops).Count
    if ($n -eq 0) { [void](Show-MspkiGuiToast -Title 'The learning path could not be read' -Text 'Its file is missing from this copy of the product. The terms and concept cards are still here.' -Tone Warn); return $false }
    if ($Key) { for ($i = 0; $i -lt $n; $i++) { if ([string]$p.Stops[$i].Key -eq $Key) { $Index = $i } } }
    if ($Index -lt 0) { $Index = $(if ([int]$p.NextNumber -gt 0) { [int]$p.NextNumber - 1 } else { 0 }) }
    if ($Index -ge $n) { $Index = $n - 1 }
    $g.LearnPathIndex = $Index
    $stop = $p.Stops[$Index]
    foreach ($s in @($p.Stops)) { $s.Current = ([string]$s.Key -eq [string]$stop.Key) }
    $last = ($Index -eq $n - 1)
    $ui.LearnPathPanel.DataContext = $stop
    $ui.LearnPathSteps.ItemsSource = @($p.Stops)
    $ui.TxtLearnPathNext.Text = $(if ($last) { 'Done' } else { 'Done, next stop' })
    [System.Windows.Automation.AutomationProperties]::SetName($ui.BtnLearnPathNext, $(if ($last) { 'Done: this is the last stop' } else { 'Done, next stop' }))
    $ui.BtnLearnPathSkip.Visibility = $(if ($last) { 'Collapsed' } else { 'Visible' })
    $ui.BtnLearnPathBack.IsEnabled = ($Index -gt 0)
    [System.Windows.Automation.AutomationProperties]::SetName($ui.LearnPathPanel, [string]$stop.PanelName)
    # The list no longer marks a term: the card shows the path now, and choosing any term brings the terms back.
    $ui.LearnList.SelectedItem = $null
    $ui.LearnDetail.Visibility = 'Collapsed'
    $ui.LearnPathPanel.Visibility = 'Visible'
    $ui.LearnDetailScroll.ScrollToTop()
    Update-MspkiGuiLearningCard
    if ($Focus) { [void]$ui.BtnLearnPathNext.Focus() }
    return $true
}

function Close-MspkiGuiLearningPath {
    # Back to the terms: the card shows a term again (the first one when none is chosen).
    $ui = $script:MspkiGui.Ui
    $ui.LearnPathPanel.Visibility = 'Collapsed'
    $ui.LearnDetail.Visibility = 'Visible'
    if ($null -eq $ui.LearnList.SelectedItem -and @($ui.LearnList.Items).Count -gt 0) { $ui.LearnList.SelectedIndex = 0 }
}

function Open-MspkiGuiLearningPath {
    <#
    .SYNOPSIS
    Opens the Learn page on the learning path: the stop with -Key, else the first stop that is not done.
    #>
    [CmdletBinding()]
    param([string]$Key = '')
    Select-MspkiGuiTab -Index 8
    [void](Show-MspkiGuiLearningStop -Key $Key -Focus)
}

function Step-MspkiGuiLearningPath {
    # "Done, next stop" keeps the stop as done in the settings; "Skip this stop" and "Back" only move. After the last stop the terms are back.
    param([int]$By = 1, [switch]$Done)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $p = $g.LearnPath
    if ($null -eq $p -or @($p.Stops).Count -eq 0) { return }
    $n = @($p.Stops).Count
    $i = [math]::Max(0, [math]::Min($n - 1, [int]$g.LearnPathIndex))
    if ($Done) {
        $key = [string]$p.Stops[$i].Key
        if (@($g.Settings.LearnDone) -notcontains $key) {
            $g.Settings.LearnDone = [string[]](@($g.Settings.LearnDone | Where-Object { $_ }) + $key)
            [void](Save-MspkiGuiSettings -Settings $g.Settings -AllowedRoot ([string]$g.OutputRoot))
        }
        if ($i -ge $n - 1) {
            $g.LearnPath = Get-MspkiGuiLearningModel
            Update-MspkiGuiLearningCard
            Close-MspkiGuiLearningPath
            $open = @($g.LearnPath.Stops | Where-Object { -not $_.Done }).Count
            if ($open -eq 0) { [void](Show-MspkiGuiToast -Title 'Learning path done' -Text 'Every stop is done. The path stays on this page: open any stop again at any time.' -Tone Good) }
            else { [void](Show-MspkiGuiToast -Title 'End of the learning path' -Text ('{0} still open. The path goes on with the first of them.' -f (Format-MspkiGuiCount -Count $open -Singular 'stop is' -Plural 'stops are')) -Tone Info) }
            [void]$ui.BtnLearnPath.Focus()
            return
        }
    }
    $j = [math]::Max(0, [math]::Min($n - 1, $i + $By))
    [void](Show-MspkiGuiLearningStop -Index $j)
    # The key that was pressed keeps the focus, so Enter walks the path; at the first stop "Back" is off and "Done, next stop" takes it.
    if ($By -lt 0 -and $ui.BtnLearnPathBack.IsEnabled) { [void]$ui.BtnLearnPathBack.Focus() }
    elseif (-not $Done -and $By -gt 0 -and $ui.BtnLearnPathSkip.Visibility -eq 'Visible') { [void]$ui.BtnLearnPathSkip.Focus() }
    else { [void]$ui.BtnLearnPathNext.Focus() }
}

function Invoke-MspkiGuiLearningShow {
    # "Show me": the real thing of the stop on show, on its own page (a page, or a command of the window).
    $ui = $script:MspkiGui.Ui
    $stop = $ui.LearnPathPanel.DataContext
    if ($null -eq $stop) { return }
    $cmd = [string]$stop.ShowCommand
    if ($cmd -match '^page:(\d+)$') { Select-MspkiGuiTab -Index ([int]$Matches[1]); Set-MspkiGuiFocusLater -Element $ui.NavList }
    elseif ($cmd) { Invoke-MspkiGuiCommand -Name $cmd }
}

function Open-MspkiGuiKeySheet {
    # GUI-10: every key of the window in one sheet (Shift+F1, the command palette, the button on the Learn page). Esc or Close puts the
    # keyboard back where it was.
    [CmdletBinding()]
    param()
    return (Open-MspkiGuiSheet -Sheet (Get-MspkiGuiKeySheet))
}