# Themes (GX5): light and dark palettes (Palette.Light.xaml / Palette.Dark.xaml, data only), high contrast built from the Windows
# SystemColors, and the choice: follow Windows (the default), light or dark. Every brush in the window is a DynamicResource, so a new
# palette applies at once. Following Windows reads one per-user setting (AppsUseLightTheme) and SystemParameters.HighContrast every
# two seconds: a read, never a write.

$script:MspkiGuiThemeModes = @('Auto', 'Light', 'Dark')
$script:MspkiGuiPaletteCache = @{}

# Pairs that must stay readable in every palette (foreground, background, minimum ratio): body text 4.5:1 (WCAG 2.x AA), data colours,
# control borders and icons on their own 3:1 (WCAG 1.4.11 non-text contrast).
$script:MspkiGuiContrastPairs = @(
    @('B.Text', 'B.Window', 4.5), @('B.Text', 'B.Nav', 4.5), @('B.Text', 'B.Card', 4.5), @('B.Text', 'B.GridAlt', 4.5), @('B.Text', 'B.Select', 4.5), @('B.Text', 'B.Hover', 4.5),
    @('B.Text', 'B.NeutralBack', 4.5), @('B.Text', 'B.AccentSoft', 4.5),
    @('B.Muted', 'B.Window', 4.5), @('B.Muted', 'B.Nav', 4.5), @('B.Muted', 'B.Card', 4.5), @('B.Muted', 'B.GridAlt', 4.5),
    @('B.GoodFore', 'B.GoodBack', 4.5), @('B.WarnFore', 'B.WarnBack', 4.5), @('B.BadFore', 'B.BadBack', 4.5), @('B.InfoFore', 'B.InfoBack', 4.5), @('B.Text', 'B.InfoBack', 4.5), @('B.Accent', 'B.InfoBack', 4.5),
    @('B.AdminFore', 'B.AdminBack', 4.5), @('B.NeutralFore', 'B.NeutralBack', 4.5),
    @('B.GoodFore', 'B.Card', 4.5), @('B.WarnFore', 'B.Card', 4.5), @('B.BadFore', 'B.Card', 4.5), @('B.InfoFore', 'B.Card', 4.5), @('B.AdminFore', 'B.Card', 4.5),
    @('B.Accent', 'B.Card', 4.5), @('B.AccentDark', 'B.Card', 4.5), @('B.AccentDark', 'B.AccentSoft', 4.5),
    @('B.OnAccent', 'B.Accent', 4.5), @('B.OnAccent', 'B.AccentDark', 4.5),
    @('B.OnHeader', 'B.Header', 4.5), @('B.HeaderSub', 'B.Header', 4.5), @('B.OnHeader', 'B.HeaderHover', 4.5),
    @('B.OnHeader', 'B.HeaderAdminBack', 4.5), @('B.HeaderAdminFore', 'B.HeaderAdminBack', 4.5), @('B.HeaderAdminLine', 'B.Header', 3.0),
    @('B.GoodData', 'B.Card', 3.0), @('B.WarnData', 'B.Card', 3.0), @('B.BadData', 'B.Card', 3.0), @('B.AdminData', 'B.Card', 3.0), @('B.InfoData', 'B.Card', 3.0),
    @('B.NeutralData', 'B.Card', 3.0), @('B.BorderStrong', 'B.Card', 3.0), @('B.Accent', 'B.Window', 3.0),
    @('B.OnData', 'B.GoodData', 3.0), @('B.OnData', 'B.BadData', 3.0), @('B.OnData', 'B.InfoData', 3.0), @('B.OnData', 'B.AdminData', 3.0)
)

# GUI-9 (C3B-05): the colours of the four contrast themes Windows 11 ships (Settings > Accessibility > Contrast themes), as its own
# theme files give them. Data for tests and review frames only: the window itself always takes Windows' SystemColors, so a theme the
# user edited is followed too. Keys as Get-MspkiGuiHighContrastBrush takes them.
$script:MspkiGuiContrastThemes = [ordered]@{
    Aquatic  = @{ Window = '#202020'; WindowText = '#FFFFFF'; Highlight = '#8EE3F0'; HighlightText = '#263B50'; GrayText = '#A6A6A6'; ActiveCaption = '#F5C52A'; ActiveCaptionText = '#000000' }
    Desert   = @{ Window = '#FFFAEF'; WindowText = '#3D3D3D'; Highlight = '#903909'; HighlightText = '#FFF5E3'; GrayText = '#676767'; ActiveCaption = '#365879'; ActiveCaptionText = '#FFFFFF' }
    Dusk     = @{ Window = '#2D3236'; WindowText = '#FFFFFF'; Highlight = '#A1BFDE'; HighlightText = '#212D3B'; GrayText = '#A6A6A6'; ActiveCaption = '#DAFDFF'; ActiveCaptionText = '#000000' }
    NightSky = @{ Window = '#000000'; WindowText = '#FFFFFF'; Highlight = '#D6B4FD'; HighlightText = '#2B2B2B'; GrayText = '#A6A6A6'; ActiveCaption = '#868CFF'; ActiveCaptionText = '#000000' }
}

function Get-MspkiGuiRelativeLuminance {
    <#
    .SYNOPSIS
    WCAG 2.x relative luminance of a colour given as '#RRGGBB' or '#AARRGGBB' (alpha ignored).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Color)
    $h = $Color.TrimStart('#')
    if ($h.Length -eq 8) { $h = $h.Substring(2) }
    $c = foreach ($i in 0, 2, 4) {
        $v = [Convert]::ToInt32($h.Substring($i, 2), 16) / 255.0
        if ($v -le 0.03928) { $v / 12.92 } else { [Math]::Pow(($v + 0.055) / 1.055, 2.4) }
    }
    return (0.2126 * $c[0] + 0.7152 * $c[1] + 0.0722 * $c[2])
}

function Get-MspkiGuiContrastRatio {
    <#
    .SYNOPSIS
    WCAG contrast ratio (1 to 21) between two colours.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Foreground, [Parameter(Mandatory = $true)][string]$Background)
    $a = Get-MspkiGuiRelativeLuminance -Color $Foreground
    $b = Get-MspkiGuiRelativeLuminance -Color $Background
    return (([Math]::Max($a, $b) + 0.05) / ([Math]::Min($a, $b) + 0.05))
}

function Read-MspkiGuiPaletteColor {
    <#
    .SYNOPSIS
    The colours of a palette file as a table key -> '#RRGGBB' (read as XML: no WPF needed). Used by the contrast test.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    $x = New-Object System.Xml.XmlDocument
    $x.Load($Path)
    $ns = New-Object System.Xml.XmlNamespaceManager($x.NameTable)
    $ns.AddNamespace('p', 'http://schemas.microsoft.com/winfx/2006/xaml/presentation')
    $ns.AddNamespace('x', 'http://schemas.microsoft.com/winfx/2006/xaml')
    $t = @{}
    foreach ($n in $x.SelectNodes('//p:SolidColorBrush', $ns)) { $t[$n.GetAttribute('Key', 'http://schemas.microsoft.com/winfx/2006/xaml')] = $n.GetAttribute('Color') }
    return $t
}

function Test-MspkiGuiWindowsDarkMode {
    <#
    .SYNOPSIS
    True when Windows is set to dark mode for apps (HKCU ...\Themes\Personalize, AppsUseLightTheme = 0). Read only; $false when unknown.
    #>
    [CmdletBinding()]
    param()
    try {
        $v = [Microsoft.Win32.Registry]::GetValue('HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize', 'AppsUseLightTheme', $null)
        return ($null -ne $v -and [int]$v -eq 0)
    }
    catch { return $false }
}

function Resolve-MspkiGuiTheme {
    <#
    .SYNOPSIS
    The palette to show: HighContrast whenever Windows high contrast is on, otherwise the user's choice (Light, Dark), or Windows' own
    setting for Auto.
    #>
    [CmdletBinding()]
    param([ValidateSet('Auto', 'Light', 'Dark')][string]$Mode = 'Auto', [bool]$WindowsDark = $false, [bool]$HighContrast = $false)
    if ($HighContrast) { return 'HighContrast' }
    if ($Mode -eq 'Light') { return 'Light' }
    if ($Mode -eq 'Dark') { return 'Dark' }
    if ($WindowsDark) { return 'Dark' }
    return 'Light'
}

function New-MspkiGuiHighContrastPalette {
    <#
    .SYNOPSIS
    A palette with the same keys whose brushes are the Windows high-contrast SystemColors (window, text, highlight, grey text, caption).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string[]]$Keys, [hashtable]$Colors)
    $sc = Get-MspkiGuiHighContrastBrush -Colors $Colors
    $d = New-Object System.Windows.ResourceDictionary
    foreach ($k in $Keys) {
        $b = $sc.WindowText
        switch -Regex ($k) {
            '^B\.(Window|Nav|Card|GridHead|GridAlt|Hover|SubtleHover|DisabledBack|AccentSoft|NeutralBack|FieldHover|NavSelect|Badge|FocusRingInner|(Good|Warn|Bad|Info|Admin)Back)$' { $b = $sc.Window; break }
            '^B\.(Accent|AccentDark|AccentPressed|Select|Pressed|(Good|Warn|Bad|Info|Admin)Data|CloseHover|CloseHoverPressed|HeaderHover|HeaderPressed)$' { $b = $sc.Highlight; break }
            # REL-2D (C3C-11): the focus ring over a selected row stands on the highlight, so it has the highlight's own text colour.
            '^B\.(OnAccent|OnData|FocusRingSelected)$' { $b = $sc.HighlightText; break }
            '^B\.(Disabled|NeutralData)$' { $b = $sc.GrayText; break }
            # GUI-8 (V2-03): the Administrator badge sits on the header, so its back is the caption and its line and glyph the caption text.
            '^B\.(Header|HeaderAdminBack)$' { $b = $sc.ActiveCaption; break }
            '^B\.(OnHeader|HeaderSub|HeaderLine|HeaderAdminLine|HeaderAdminFore)$' { $b = $sc.ActiveCaptionText; break }
        }
        $d[$k] = $b
    }
    return $d
}

function Get-MspkiGuiHighContrastBrush {
    <#
    .SYNOPSIS
    The seven system brushes the high-contrast palette is built from: Window, WindowText, Highlight, HighlightText, GrayText,
    ActiveCaption, ActiveCaptionText. Without -Colors they are Windows' own SystemColors (what the window uses). -Colors gives a
    colour set by name ('#RRGGBB'), so that a test or a review frame can show the window as another Windows contrast theme would.
    #>
    [CmdletBinding()]
    param([hashtable]$Colors)
    $sc = [System.Windows.SystemColors]
    $t = @{
        Window = $sc::WindowBrush; WindowText = $sc::WindowTextBrush; Highlight = $sc::HighlightBrush; HighlightText = $sc::HighlightTextBrush
        GrayText = $sc::GrayTextBrush; ActiveCaption = $sc::ActiveCaptionBrush; ActiveCaptionText = $sc::ActiveCaptionTextBrush
    }
    if ($null -ne $Colors) {
        foreach ($k in @($t.Keys)) {
            if (-not $Colors.ContainsKey($k)) { continue }
            # ::new, not New-Object: an object from New-Object reaches WPF inside PowerShell's wrapper, which is not a brush.
            $b = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color][System.Windows.Media.ColorConverter]::ConvertFromString([string]$Colors[$k]))
            $b.Freeze()
            $t[$k] = $b
        }
    }
    return $t
}

function Set-MspkiGuiPalette {
    <#
    .SYNOPSIS
    Puts the palette of a theme into a window (the first merged dictionary of its resources). The one place that swaps the palette.
    -Colors: for HighContrast only, a colour set instead of Windows' own SystemColors (tests and review frames).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Window,
        [Parameter(Mandatory = $true)][ValidateSet('Light', 'Dark', 'HighContrast')][string]$Theme,
        [hashtable]$Colors
    )
    $palette = Import-MspkiGuiPalette -Theme $Theme -Colors $Colors
    $Window.Resources.MergedDictionaries[0] = $palette
    Update-MspkiGuiSelectionScope -Theme $Theme -Keys @($palette.Keys | ForEach-Object { [string]$_ }) -Colors $Colors
}

# GUI-9 (C3B-05): the selected row in Windows' contrast themes. A selected row is drawn on the system highlight colour, and in a
# contrast theme the only colour sure to be readable on it is the highlight's own text colour (Windows' rule for every selected item).
# The texts of a row take many palette brushes (text, muted, the status colours, pills, icons), so the row does not recolour them one by
# one: every selected row carries one shared resource dictionary, the selection scope. It is empty in the light and the dark theme
# (their selection colour is a soft tint that every text colour is readable on), and in high contrast it maps every palette key to one
# of two system brushes: what a row draws as a background becomes the highlight colour, everything else the highlight's text colour.
$script:MspkiGuiSelectionScope = $null
# Palette keys a row uses as a background (they are the window colour in the high-contrast palette), the selection colour itself, and
# the two "text on a filled mark" keys, which swap with their fill so that a filled mark stays readable.
$script:MspkiGuiSelectionBackKeys = '^B\.(Window|Nav|Card|GridHead|GridAlt|Hover|SubtleHover|DisabledBack|AccentSoft|NeutralBack|FieldHover|NavSelect|Badge|FocusRingInner|(Good|Warn|Bad|Info|Admin)Back|Select|Pressed|OnAccent|OnData)$'

function Get-MspkiGuiSelectionScope {
    <#
    .SYNOPSIS
    The one resource dictionary every selected row carries (created on first use; needs the WPF assemblies).
    #>
    [CmdletBinding()]
    param()
    if ($null -eq $script:MspkiGuiSelectionScope) { $script:MspkiGuiSelectionScope = New-Object System.Windows.ResourceDictionary }
    return $script:MspkiGuiSelectionScope
}

function Update-MspkiGuiSelectionScope {
    <#
    .SYNOPSIS
    Fills the selection scope for a theme: empty for Light and Dark; for HighContrast every palette key becomes the system highlight
    colour (backgrounds) or the highlight's text colour (everything else). Rows that are selected now follow at once.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][ValidateSet('Light', 'Dark', 'HighContrast')][string]$Theme, [string[]]$Keys = @(), [hashtable]$Colors)
    $scope = Get-MspkiGuiSelectionScope
    # Emptied on its own, not inside the batch below: only then are the rows told that the keys are gone (a batch reports the keys
    # it ends with, so a row would keep the highlight colours after the switch back to the light or the dark theme).
    if ($scope.Count -gt 0) { $scope.Clear() }
    if ($Theme -ne 'HighContrast') { return }
    $sc = Get-MspkiGuiHighContrastBrush -Colors $Colors
    # One notification to the rows for all keys, not one per key.
    $scope.BeginInit()
    try { foreach ($k in $Keys) { $scope[$k] = $(if ($k -match $script:MspkiGuiSelectionBackKeys) { $sc.Highlight } else { $sc.HighlightText }) } }
    finally { $scope.EndInit() }
}

function Set-MspkiGuiSelectionScope {
    <#
    .SYNOPSIS
    Gives a row the selection scope when it is selected and takes it away when it is not. A tree row holds its children, so only
    its own line (the "Bd" part of its template) carries the scope. -Retry: internal (a tree row whose template was not there yet).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Row, [bool]$Selected, [switch]$Retry)
    $target = $Row
    if ($Row -is [System.Windows.Controls.TreeViewItem]) {
        [void]$Row.ApplyTemplate()
        $bd = $null
        if ($null -ne $Row.Template) { $bd = $Row.Template.FindName('Bd', $Row) }
        if ($bd -isnot [System.Windows.FrameworkElement]) {
            if ($Selected -and -not $Retry) {
                $again = [System.Action[object]]{ param($r) if ($r.IsSelected) { Set-MspkiGuiSelectionScope -Row $r -Selected $true -Retry } }
                [void]$Row.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, $again, $Row)
            }
            return
        }
        $target = $bd
    }
    $scope = Get-MspkiGuiSelectionScope
    $merged = $target.Resources.MergedDictionaries
    $has = $merged.Contains($scope)
    if ($Selected -and -not $has) { $merged.Add($scope) }
    elseif (-not $Selected -and $has) { [void]$merged.Remove($scope) }
}

function Register-MspkiGuiSelectionScope {
    <#
    .SYNOPSIS
    Wires the selection scope to a window: every row of a list, table or tree (also of a filter's open list) gets it when it becomes
    selected and loses it when it is no longer selected. -Lists: lists whose rows are written in the XAML and may be selected already.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Window, [object[]]$Lists = @())
    # A page (a tab item) is "selected" too and holds the whole page, so only rows are taken, never every selectable thing.
    $on = [System.Windows.RoutedEventHandler]{ param($s, $e) try { if (Test-MspkiGuiSelectableRow -Element $e.OriginalSource) { Set-MspkiGuiSelectionScope -Row $e.OriginalSource -Selected $true } } catch { $null = $_ } }
    $off = [System.Windows.RoutedEventHandler]{ param($s, $e) try { if (Test-MspkiGuiSelectableRow -Element $e.OriginalSource) { Set-MspkiGuiSelectionScope -Row $e.OriginalSource -Selected $false } } catch { $null = $_ } }
    $Window.AddHandler([System.Windows.Controls.Primitives.Selector]::SelectedEvent, $on, $true)
    $Window.AddHandler([System.Windows.Controls.Primitives.Selector]::UnselectedEvent, $off, $true)
    $Window.AddHandler([System.Windows.Controls.TreeViewItem]::SelectedEvent, $on, $true)
    $Window.AddHandler([System.Windows.Controls.TreeViewItem]::UnselectedEvent, $off, $true)
    foreach ($list in $Lists) {
        if ($null -eq $list) { continue }
        foreach ($item in @($list.Items)) { if ((Test-MspkiGuiSelectableRow -Element $item) -and $item.IsSelected) { Set-MspkiGuiSelectionScope -Row $item -Selected $true } }
    }
}

function Test-MspkiGuiSelectableRow {
    <#
    .SYNOPSIS
    True for the row of a list (also of a filter's open list), of a table or of a tree.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Element)
    return (($Element -is [System.Windows.Controls.ListBoxItem]) -or ($Element -is [System.Windows.Controls.DataGridRow]) -or ($Element -is [System.Windows.Controls.TreeViewItem]))
}

function Import-MspkiGuiPalette {
    <#
    .SYNOPSIS
    The ResourceDictionary of a theme (Light, Dark or HighContrast). The two palette files are read once and kept.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][ValidateSet('Light', 'Dark', 'HighContrast')][string]$Theme, [hashtable]$Colors)
    if ($Theme -ne 'HighContrast' -and $script:MspkiGuiPaletteCache.ContainsKey($Theme)) { return $script:MspkiGuiPaletteCache[$Theme] }
    $light = $null
    if ($script:MspkiGuiPaletteCache.ContainsKey('Light')) { $light = $script:MspkiGuiPaletteCache['Light'] }
    if ($Theme -eq 'HighContrast') {
        if ($null -eq $light) { $light = Import-MspkiGuiPalette -Theme Light }
        return (New-MspkiGuiHighContrastPalette -Keys @($light.Keys | ForEach-Object { [string]$_ }) -Colors $Colors)
    }
    $path = Join-Path $PSScriptRoot ('Palette.{0}.xaml' -f $Theme)
    $stream = [System.IO.File]::OpenRead($path)
    try { $d = [System.Windows.Markup.XamlReader]::Load($stream) }
    finally { $stream.Dispose() }
    $script:MspkiGuiPaletteCache[$Theme] = $d
    return $d
}

function Set-MspkiGuiTheme {
    <#
    .SYNOPSIS
    Applies a theme choice (Auto follows Windows) to the open window: swaps the palette, redraws what the code draws (score ring, area
    bars, map) and updates the theme button. -Force applies even when the palette has not changed.
    #>
    [CmdletBinding()]
    param([ValidateSet('Auto', 'Light', 'Dark')][string]$Mode = 'Auto', [switch]$Force)
    $g = $script:MspkiGui
    if ($null -eq $g -or $null -eq $g.Window) { return }
    $g.ThemeMode = $Mode
    $eff = Resolve-MspkiGuiTheme -Mode $Mode -WindowsDark (Test-MspkiGuiWindowsDarkMode) -HighContrast ([System.Windows.SystemParameters]::HighContrast)
    $changed = ($eff -ne [string]$g.ThemeEffective)
    if ($changed -or $Force) {
        Set-MspkiGuiPalette -Window $g.Window -Theme $eff
        $g.ThemeEffective = $eff
        if ($null -ne $g.Score) {
            try { Update-MspkiGuiScoreView -Score $g.Score; Update-MspkiGuiActionView -Actions $g.Actions; Invoke-MspkiGuiMapDraw -Force } catch { $null = $_ }
        }
        # GUI-8 (rubric A4): the full-page map is drawn by code with the palette's colours of that moment, so it is drawn again too
        # (same filters, zoom and selection); before, its node icons kept the other theme's colours until a filter changed.
        if ($null -ne $g.MapPageDrawn) { try { Update-MspkiGuiMapPage } catch { $null = $_ } }
    }
    $ui = $g.Ui
    if ($ui.ContainsKey('BtnTheme')) {
        $glyph = @{ Auto = 0xE7F4; Light = 0xE706; Dark = 0xE708 }[$Mode]
        $words = @{ Auto = 'follow Windows'; Light = 'light'; Dark = 'dark' }[$Mode]
        $next = @{ Auto = 'light'; Light = 'dark'; Dark = 'follow Windows' }[$Mode]
        $now = $words; if ($eff -eq 'HighContrast') { $now = $words + ' (Windows high contrast is on, so its colours are used)' }
        $ui.BtnTheme.Content = [string][char]$glyph
        $ui.BtnTheme.ToolTip = ('Theme: {0}. Click for {1}.' -f $now, $next)
        [System.Windows.Automation.AutomationProperties]::SetName($ui.BtnTheme, ('Theme: {0} (click for {1})' -f $words, $next))
    }
    # Reduced motion also stills the popup fade (the window's own animations ask Test-MspkiGuiReducedMotion each time).
    if ($ui.ContainsKey('PopScore')) { $ui.PopScore.PopupAnimation = $(if (Test-MspkiGuiReducedMotion) { 'None' } else { 'Fade' }) }
}

function Switch-MspkiGuiTheme {
    <#
    .SYNOPSIS
    The theme button: follow Windows -> light -> dark -> follow Windows.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $cur = [string]$g.ThemeMode; if (-not $cur) { $cur = 'Auto' }
    $next = @{ Auto = 'Light'; Light = 'Dark'; Dark = 'Auto' }[$cur]
    Set-MspkiGuiTheme -Mode $next
    $eff = [string]$g.ThemeEffective
    [void](Show-MspkiGuiToast -Text ('Theme: {0}.' -f @{ Auto = 'follow Windows'; Light = 'light'; Dark = 'dark' }[$next]) -Seconds 3 -Tone Info)
    $null = $eff
}

function Start-MspkiGuiThemeWatch {
    <#
    .SYNOPSIS
    Follows Windows while the window is open: every two seconds, a change of dark mode (when the choice is Auto) or of high contrast
    applies the matching palette. Stopped when the window closes.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $t = New-Object System.Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromSeconds(2)
    $t.Add_Tick({
        $s = $script:MspkiGui
        try {
            $eff = Resolve-MspkiGuiTheme -Mode ([string]$s.ThemeMode) -WindowsDark (Test-MspkiGuiWindowsDarkMode) -HighContrast ([System.Windows.SystemParameters]::HighContrast)
            if ($eff -ne [string]$s.ThemeEffective) { Set-MspkiGuiTheme -Mode ([string]$s.ThemeMode) }
        }
        catch { $null = $_ }
    })
    $t.Start()
    $g.ThemeTimer = $t
}
