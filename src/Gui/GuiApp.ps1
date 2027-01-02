# GUI application: loads the window, runs the engine in a background runspace and shows the results.
# The window only displays and filters. Every check stays in the engine (src\Model, Probes, Discovery, Analyzers).
# State lives in $script:MspkiGui because event handlers run after the function that wired them has returned.

$script:MspkiGui = $null

# The mission-control Overview (score, actions, discovery map) lives in two files next to this one; they are loaded with it, so
# every caller of this file (the start script, the tests) gets them.
. (Join-Path $PSScriptRoot 'GuiMission.ps1')
. (Join-Path $PSScriptRoot 'GuiMapView.ps1')
. (Join-Path $PSScriptRoot 'GuiMapPage.ps1')
. (Join-Path $PSScriptRoot 'GuiLifecycle.ps1')
. (Join-Path $PSScriptRoot 'GuiTimelinePage.ps1')
. (Join-Path $PSScriptRoot 'GuiHistory.ps1')
. (Join-Path $PSScriptRoot 'GuiHistoryPage.ps1')
. (Join-Path $PSScriptRoot 'GuiState.ps1')
. (Join-Path $PSScriptRoot 'GuiPalette.ps1')
. (Join-Path $PSScriptRoot 'GuiTheme.ps1')
. (Join-Path $PSScriptRoot 'GuiLearn.ps1')
. (Join-Path $PSScriptRoot 'GuiLearnPage.ps1')
. (Join-Path $PSScriptRoot 'GuiSummary.ps1')
. (Join-Path $PSScriptRoot 'GuiPki.ps1')
. (Join-Path $PSScriptRoot 'GuiPkiPage.ps1')
. (Join-Path $PSScriptRoot 'GuiFix.ps1')
. (Join-Path $PSScriptRoot 'GuiFixPage.ps1')
# GUI-7 Priority 3: the watch-list, this computer's certificates and the three sheets (CA certificate, thresholds, rights).
. (Join-Path $PSScriptRoot 'GuiCerts.ps1')
. (Join-Path $PSScriptRoot 'GuiCertsPage.ps1')
# GUI-8 Priority 2: the Quantum Readiness page (view model and window side).
. (Join-Path $PSScriptRoot 'GuiQuantum.ps1')
. (Join-Path $PSScriptRoot 'GuiQuantumPage.ps1')
# MIG-GUI: the "Plan a migration" page and the Migration view of the Discovery map (view model and window side).
. (Join-Path $PSScriptRoot 'GuiMigration.ps1')
. (Join-Path $PSScriptRoot 'GuiMigrationPage.ps1')

function Import-MspkiGuiAssembly {
    <#
    .SYNOPSIS
    Loads the in-box WPF assemblies the window needs. Only these three; nothing is compiled or downloaded.
    #>
    [CmdletBinding()]
    param()
    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase
}

function Test-MspkiGuiApartment {
    <#
    .SYNOPSIS
    True when the current thread is single-threaded (STA), which WPF windows need.
    #>
    [CmdletBinding()]
    param()
    return ([System.Threading.Thread]::CurrentThread.GetApartmentState() -eq [System.Threading.ApartmentState]::STA)
}

function Get-MspkiGuiIconFace {
    <#
    .SYNOPSIS
    The icon fonts of this Windows (GlyphTypeface objects), in the order the theme names them: Windows 11's first, then Windows 10's.
    Nothing when this Windows has none of them.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Window)
    foreach ($name in ([string]$Window.FindResource('F.Icons').Source -split ',')) {
        $face = $null
        if ((New-Object System.Windows.Media.Typeface($name.Trim())).TryGetGlyphTypeface([ref]$face) -and @($face.FamilyNames.Values) -contains $name.Trim()) { $face }
    }
}

function New-MspkiGuiWindow {
    <#
    .SYNOPSIS
    Loads the window from its XAML file (the theme file next to it is merged by the XAML itself) and returns the window
    and a table of its named controls.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$XamlPath)
    $full = [System.IO.Path]::GetFullPath($XamlPath)
    $xaml = [System.IO.File]::ReadAllText($full, [System.Text.Encoding]::UTF8)
    $ctx = New-Object System.Windows.Markup.ParserContext
    $ctx.BaseUri = New-Object System.Uri($full)
    $stream = New-Object System.IO.MemoryStream(, [System.Text.Encoding]::UTF8.GetBytes($xaml))
    $window = $null
    try { $window = [System.Windows.Markup.XamlReader]::Load($stream, $ctx) }
    finally { $stream.Dispose() }
    # The icon font of this Windows, for the icons that are drawn only (theme styles Icon and ToneIcon).
    $faces = @(Get-MspkiGuiIconFace -Window $window)
    if ($faces.Count -gt 0) { $window.Resources['F.IconFile'] = $faces[0].FontUri }
    # ... and the file of the window's own font, for the words of a large table that are drawn only (style PkiCellWord).
    $face = $null
    if ((New-Object System.Windows.Media.Typeface(([string]$window.FontFamily.Source -split ',')[0].Trim())).TryGetGlyphTypeface([ref]$face)) { $window.Resources['F.TextFile'] = $face.FontUri }
    $ui = @{}
    foreach ($m in [regex]::Matches($xaml, 'x:Name="(\w+)"')) {
        $n = $m.Groups[1].Value
        $c = $window.FindName($n)
        if ($null -ne $c) { $ui[$n] = $c }
    }
    return [pscustomobject]@{ Window = $window; Ui = $ui }
}

function Assert-MspkiGuiNoTestDialog {
    <#
    .SYNOPSIS
    The one seam in front of everything that leaves the window: a Windows message box, the open-file dialog, a file handed to the shell.
    .DESCRIPTION
    For users it does nothing. The test suite puts a list into the AppDomain slot 'MspkiTestDialogGuard' (tests\TestHelpers.ps1): then the
    attempt is recorded there and refused with an error, so a test fails at once instead of leaving a modal dialog that waits for a click
    on the real desktop, or a browser or Explorer window that outlives the run (RECOVER-1, 2026-12-02).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$What)
    $guard = [System.AppDomain]::CurrentDomain.GetData('MspkiTestDialogGuard')
    if ($null -eq $guard) { return }
    $line = '{0:u} {1}' -f [DateTime]::UtcNow, $What
    try { [void]$guard.Add($line) } catch { $null = $_ }
    throw ('Refused during a test run (nothing is shown on the desktop): {0}' -f $What)
}

function Show-MspkiGuiMessage {
    [CmdletBinding()]
    param([string]$Text, [string]$Title = 'MSPKI Health Check', [string]$Icon = 'Information')
    # Once the window is on screen every notice is an in-app toast (GX4); a Windows message box remains only for a failure before that.
    $owner = $null
    if ($null -ne $script:MspkiGui) { $owner = $script:MspkiGui.Window }
    if ($null -ne $owner -and $owner.IsVisible) {
        $tone = 'Info'; if ($Icon -eq 'Warning') { $tone = 'Warn' } elseif ($Icon -eq 'Error') { $tone = 'Bad' }
        $head = $Title; if ($head -eq 'MSPKI Health Check') { $head = '' }
        if (Show-MspkiGuiToast -Text $Text -Title $head -Tone $tone) { return }
    }
    Assert-MspkiGuiNoTestDialog -What ('a message box "{0}": {1}' -f $Title, $Text)
    [void][System.Windows.MessageBox]::Show($Text, $Title, 'OK', $Icon)
}

function Write-MspkiGuiErrorFile {
    <#
    .SYNOPSIS
    Appends one line to gui-error.log in the output folder (only if that folder exists and the file is inside it). Never throws.
    #>
    [CmdletBinding()]
    param([string]$Line)
    try {
        $g = $script:MspkiGui
        if ($null -eq $g -or -not $g.OutputRoot -or -not (Test-Path -LiteralPath $g.OutputRoot -PathType Container)) { return }
        $root = [System.IO.Path]::GetFullPath([string]$g.OutputRoot).TrimEnd('\') + '\'
        $file = [System.IO.Path]::GetFullPath((Join-Path $g.OutputRoot 'gui-error.log'))
        if (-not $file.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) { return }
        # Through the output-folder guard like every other write of this tool.
        $mod = Get-Module -Name MspkiHealthCheck
        & $mod {
            param($f, $text)
            [void](Use-MspkiOutputFolder -Path (Split-Path -Parent $f))
            Write-MspkiOutputFile -Path $f -Content $text -Append
        } $file (('{0} {1}{2}' -f [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ'), $Line, [Environment]::NewLine))
    }
    catch { }
}

function Invoke-MspkiGuiUnhandledError {
    <#
    .SYNOPSIS
    The one place where an unexpected error in the window ends up (audit 2 M6): it is written to the Run log (and gui-error.log), shown
    once in a message, and the window stays alive. A run in progress is cancelled cleanly (partial results are still written). Never throws.
    .OUTPUTS
    $true (the error is handled), so a Dispatcher handler can set Handled.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Exception, [string]$Source = 'window', [switch]$Fatal)
    try {
        $text = Format-MspkiGuiErrorText -Exception $Exception
        $g = $script:MspkiGui
        $line = 'Unexpected error in the window ({0}): {1}' -f $Source, $text
        if ($null -ne $Exception) { $line += ' [{0}]' -f $Exception.GetType().FullName }
        try { if ($null -ne $g) { Add-MspkiGuiLogRow -Row (New-MspkiGuiLogRow -Text $line -Level 'Error'); Update-MspkiGuiLogView } } catch { }
        Write-MspkiGuiErrorFile -Line $line
        $runNote = ''
        if ($null -ne $g -and $null -ne $g.Run) {
            $run = $g.Run
            $engineDone = $false
            try { $engineDone = [bool]$run.Handle.IsCompleted } catch { }
            if (-not $engineDone) {
                # Cancel through the same flag the Cancel button sets: the engine stops at the next probe and writes partial results.
                try { $run.Control['Cancel'] = $true; if ($null -eq $run.CancelRequested) { $run.CancelRequested = [DateTime]::Now } } catch { }
                try { $g.Ui.BtnCancel.IsEnabled = $false } catch { }
                try { Set-MspkiGuiState -Text 'An error occurred in the window; the run is being cancelled (partial results are still written).' -State Warn } catch { }
                $runNote = ' The run in progress is being cancelled; partial results are still written.'
            }
            else {
                # The engine already finished, so the error is in showing the results. After repeated errors give the run up, so the
                # timer does not raise the same error forever; results.json and the report are already on disk.
                $g.CrashRepeats = 1 + [int]$g.CrashRepeats
                if ($g.CrashRepeats -ge 3) {
                    try { $g.Timer.Stop() } catch { }
                    try { Stop-MspkiGuiRunspace -Run $run } catch { }
                    $g.Run = $null
                    try { Set-MspkiGuiBusy -Busy $false } catch { }
                    try { Set-MspkiGuiState -Text ('The results could not be shown (see the Run log). The run finished; its files are in {0}. Use Open results to try again.' -f (Format-MspkiGuiShownPath -Path $g.OutputRoot)) -State Warn } catch { }
                    $runNote = ' The run had finished; its files are in the output folder.'
                }
            }
            # A handled exception can leave a DispatcherTimer silent: arm it again.
            try { if ($null -ne $g.Run -and $null -ne $g.Timer) { $g.Timer.Stop(); $g.Timer.Start() } } catch { }
        }
        # One message per distinct error and at most three per session, so a repeating error cannot bury the window in dialogs.
        if ($null -ne $g) {
            if ($null -eq $g.CrashShown) { $g.CrashShown = @{} }
            $first = -not $g.CrashShown.ContainsKey($text)
            if ($first) { $g.CrashShown[$text] = $true }
            if ($first -and $g.CrashShown.Count -le 3) {
                $msg = 'Something unexpected went wrong in this window, but it is still open.{0}{0}{1}{0}{0}Details are in the Run log page.{2}' -f [Environment]::NewLine, $text, $runNote
                if ($Fatal) { $msg += ' This error could not be recovered; please save anything you need and restart the program.' }
                if ($null -ne $script:MspkiGuiErrorNotifier) { & $script:MspkiGuiErrorNotifier $msg }
                else { Show-MspkiGuiMessage -Text $msg -Title 'MSPKI Health Check' -Icon 'Warning' }
            }
        }
    }
    catch { }
    return $true
}

function Register-MspkiGuiCrashGuard {
    <#
    .SYNOPSIS
    Installs the catch-all handlers (audit 2 M6): the window's Dispatcher (an exception in any event handler or timer tick is handled
    instead of ending ShowDialog) and the AppDomain (an error on another thread is logged). Call once per window.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Window)
    $Window.Dispatcher.add_UnhandledException({
        param($sender, $e)
        $e.Handled = [bool](Invoke-MspkiGuiUnhandledError -Exception $e.Exception -Source 'Dispatcher')
    })
    # Only a log entry is possible here: the runtime ends the process after this event for an error on a non-UI thread.
    # Memory check (2026-11-29): the AppDomain event is process-wide, so the handler (and through it the window's whole session and
    # results) stays alive until it is removed: Unregister-MspkiGuiCrashGuard does that when the window closes.
    $h = [System.UnhandledExceptionEventHandler]{
        param($sender, $e)
        [void](Invoke-MspkiGuiUnhandledError -Exception ([System.Exception]$e.ExceptionObject) -Source 'AppDomain' -Fatal:([bool]$e.IsTerminating))
    }
    [System.AppDomain]::CurrentDomain.add_UnhandledException($h)
    $script:MspkiGuiDomainGuard = $h
}

function Unregister-MspkiGuiCrashGuard {
    <#
    .SYNOPSIS
    Removes the process-wide handler of Register-MspkiGuiCrashGuard (called when the window closes).
    #>
    [CmdletBinding()]
    param()
    if ($null -ne $script:MspkiGuiDomainGuard) {
        try { [System.AppDomain]::CurrentDomain.remove_UnhandledException($script:MspkiGuiDomainGuard) } catch { $null = $_ }
        $script:MspkiGuiDomainGuard = $null
    }
}

function Get-MspkiGuiBrush {
    <#
    .SYNOPSIS
    A brush from the theme (for example 'B.GoodFore').
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Key)
    return $script:MspkiGui.Window.FindResource($Key)
}

function Get-MspkiGuiToneBrush {
    [CmdletBinding()]
    param([string]$Tone)
    return (Get-MspkiGuiBrush -Key (Get-MspkiGuiToneKey -Tone $Tone))
}

function Get-MspkiGuiToneKey {
    <#
    .SYNOPSIS
    The theme key of a tone's text colour; with SetResourceReference the element then follows a theme change.
    #>
    [CmdletBinding()]
    param([string]$Tone)
    $k = @{ Good = 'B.GoodFore'; Warn = 'B.WarnFore'; Bad = 'B.BadFore'; Info = 'B.InfoFore'; Admin = 'B.AdminFore'; Neutral = 'B.NeutralFore' }[$Tone]
    if (-not $k) { $k = 'B.NeutralFore' }
    return $k
}

function Set-MspkiGuiState {
    <#
    .SYNOPSIS
    The run state in the status bar: an icon and a short sentence. Icon and text always go together.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [ValidateSet('Ready', 'Running', 'Done', 'Warn', 'Bad', 'Loaded')][string]$State = 'Ready'
    )
    $ui = $script:MspkiGui.Ui
    $spec = @{
        Ready = @(0xE946, 'Info'); Loaded = @(0xE946, 'Info'); Running = @(0xE895, 'Info'); Done = @(0xE73E, 'Good'); Warn = @(0xE7BA, 'Warn'); Bad = @(0xE711, 'Bad')
    }[$State]
    $ui.StatusIcon.Text = [string][char]$spec[0]
    $ui.StatusIcon.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, (Get-MspkiGuiToneKey -Tone $spec[1]))
    $ui.TxtStage.Text = $Text
}

# The window's small popups (in-window cards, never a system dialog), each with the button that opens it. One rule closes them all:
# Esc, a click anywhere else, the window moving or losing the focus.
$script:MspkiGuiPopups = @(@('PopScore', 'BtnScoreHow'), @('PopPkiLegend', 'BtnPkiLegend'), @('PopPkiColumns', 'BtnPkiColumns'))

function Close-MspkiGuiPopup {
    <#
    .SYNOPSIS
    Closes every open popup of the window. Returns $true when one was open. -FocusButton puts the keyboard back on the button that opened
    it (Esc); -NotUnderMouse leaves a popup open when the pointer is over it or over its button (the button's own click toggles it).
    #>
    [CmdletBinding()]
    param([switch]$FocusButton, [switch]$NotUnderMouse)
    $u = $script:MspkiGui.Ui
    $closed = $false
    foreach ($pair in $script:MspkiGuiPopups) {
        $pop = $u[$pair[0]]; $btn = $u[$pair[1]]
        if ($null -eq $pop -or -not $pop.IsOpen) { continue }
        if ($NotUnderMouse -and (($null -ne $btn -and $btn.IsMouseOver) -or ($null -ne $pop.Child -and $pop.Child.IsMouseOver))) { continue }
        $pop.IsOpen = $false; $closed = $true
        if ($FocusButton -and $null -ne $btn) { [void]$btn.Focus() }
    }
    return $closed
}

function Set-MspkiGuiClipboard {
    <#
    .SYNOPSIS
    Puts text on the clipboard. Returns $true when it is there now; when another program holds the clipboard, it returns $false at once and
    tries again from a timer (the window's thread never waits).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Text)
    try { [System.Windows.Clipboard]::SetText($Text); return $true }
    catch {
        # AUDIT-5 A5-13: another program holds the clipboard for a moment. The window does not sleep on it: a timer tries again (four
        # times, 120 ms apart) and a notice says how it ended.
        $g = $script:MspkiGui
        if ($null -eq $g -or $null -eq $g.Window) { return $false }
        $timer = New-Object System.Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromMilliseconds(120)
        $timer.Tag = @{ Text = $Text; Left = 4 }
        $timer.Add_Tick({
                param($s, $e)
                $st = $s.Tag; $st.Left--
                try { [System.Windows.Clipboard]::SetText([string]$st.Text); $s.Stop(); [void](Show-MspkiGuiToast -Text 'Copied to the clipboard.' -Tone Good) }
                catch {
                    if ($st.Left -gt 0) { return }
                    $s.Stop()
                    if (-not (Show-MspkiGuiToast -Title 'Not copied' -Text 'The clipboard is in use by another program. Try again.' -Tone Warn)) { Show-MspkiGuiMessage -Text 'The clipboard is in use by another program. Try again.' -Icon 'Warning' }
                }
            })
        $timer.Start()
        return $false
    }
}

function Set-MspkiGuiBusy {
    <#
    .SYNOPSIS
    Enables and disables the buttons and options for a running or idle window.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][bool]$Busy)
    $ui = $script:MspkiGui.Ui
    $ui.BtnRun.IsEnabled = -not $Busy
    $ui.BtnWelcomeRun.IsEnabled = -not $Busy
    $ui.BtnWelcomeOpen.IsEnabled = -not $Busy
    $ui.BtnCancel.IsEnabled = $Busy
    $ui.BtnOpenResults.IsEnabled = -not $Busy
    # F-23: the summary is of results; during a run there are none yet.
    $ui.BtnExecSummary.IsEnabled = -not $Busy
    foreach ($n in @('TxtTimeout', 'ChkSkipNetwork', 'ChkProxy', 'ChkNdesAdmin')) { $ui[$n].IsEnabled = -not $Busy }
    # While busy the Overview is the live mission control (same hero, live map); when the run ends, the results or the welcome state take over.
    if ($Busy) { Enter-MspkiGuiRunningMode }
}

function Update-MspkiGuiNavMode {
    <#
    .SYNOPSIS
    Compact navigation (icons only) when the window is narrower than 1280 px, so the pages keep their room.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g) { return }
    $ui = $g.Ui
    # A developer snapshot lays the window out at a fixed size off the window (GuiSnapshot.ps1): its width stands in for the window's.
    $viewWidth = $g.Window.ActualWidth
    if ($g.ContainsKey('ViewWidth') -and [double]$g.ViewWidth -gt 0) { $viewWidth = [double]$g.ViewWidth }
    $compact = ($viewWidth -gt 0 -and $viewWidth -lt 1280)
    if ($compact) {
        $ui.NavColumn.Width = New-Object System.Windows.GridLength(56)
        $ui.NavList.Tag = 'Compact'; $ui.NavEnv.Visibility = 'Collapsed'; $ui.NavEnvCompact.Visibility = 'Visible'
    }
    else {
        $ui.NavColumn.Width = New-Object System.Windows.GridLength(232)
        # GUI-8 (G7-6): in a short window (the root is tagged "Short") the environment is one line, as in the compact list: with its
        # five facts the page list was cut in a maximised window at 150 % scaling.
        $short = ($g.Window.Content -is [System.Windows.FrameworkElement] -and [string]$g.Window.Content.Tag -eq 'Short')
        $ui.NavList.Tag = ''
        $ui.NavEnv.Visibility = $(if ($short) { 'Collapsed' } else { 'Visible' }); $ui.NavEnvCompact.Visibility = $(if ($short) { 'Visible' } else { 'Collapsed' })
    }
    # Status tiles: one row of eight on a wide window, two rows of four otherwise.
    $cols = 4
    if ($viewWidth -ge 1600) { $cols = 8 }
    $ui.TileList.Tag = $cols
}

function Update-MspkiGuiOptionsSummary {
    <#
    .SYNOPSIS
    The one-line summary next to the Options header, so a collapsed panel still shows what will run.
    #>
    [CmdletBinding()]
    param()
    $ui = $script:MspkiGui.Ui
    $t = Test-MspkiGuiTimeout -Text ([string]$ui.TxtTimeout.Text)
    $parts = New-Object 'System.Collections.Generic.List[string]'
    if ($null -eq $t) { $parts.Add('timeout is not valid') } else { $parts.Add(('timeout {0} s' -f $t)) }
    if ([bool]$ui.ChkSkipNetwork.IsChecked) { $parts.Add('Active Directory only') } else { $parts.Add('network checks on') }
    if ([bool]$ui.ChkProxy.IsChecked) { $parts.Add('system proxy') } else { $parts.Add('direct web access') }
    if ([bool]$ui.ChkNdesAdmin.IsChecked) { $parts.Add('NDES admin probe on') } else { $parts.Add('NDES admin probe off') }
    # Said only when it is on: the default (off) keeps the line short.
    if ([bool]$ui.ChkIssued.IsChecked) { $parts.Add('issued certificates on') }
    $ui.TxtOptionsSummary.Text = ($parts -join $script:MspkiGuiDot)
}

function Update-MspkiGuiHeader {
    <#
    .SYNOPSIS
    The header strip (forest, domain, domain controller, user, Administrator badge) from a summary, or from this Windows session.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Summary = $null)
    $ui = $script:MspkiGui.Ui
    $c = Get-MspkiGuiContext -Summary $Summary
    $ui.HdrContext.ItemsSource = @($c.Items)
    # D-43: in compact navigation the globe's tooltip carries the same facts.
    $ui.NavEnvCompact.ToolTip = 'Environment' + [Environment]::NewLine + ((@($c.Items) | ForEach-Object { '{0}: {1}' -f $_.Label, $_.Value }) -join [Environment]::NewLine)
    $ui.HdrBadge.Content = $c.Badge
    $ui.NavEnvCompact.ToolTip = (@('Environment') + @($c.Items | ForEach-Object { '{0}: {1}' -f $_.Label, $_.Value })) -join [Environment]::NewLine
    return $c
}

function Add-MspkiGuiLogRow {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Row)
    $log = $script:MspkiGui.LogRows
    $log.Add($Row)
    if ($log.Count -gt 40000) { for ($i = 0; $i -lt 5000; $i++) { $log.RemoveAt(0) } }
}

function Update-MspkiGuiLogView {
    <#
    .SYNOPSIS
    Applies the log filter box and level drop-down, updates the count and (when asked) scrolls to the newest line.
    #>
    [CmdletBinding()]
    param([switch]$Scroll)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $g.LogFilter.Text = ([string]$ui.FltLog.Text).Trim().ToLowerInvariant()
    $g.LogFilter.Level = [string]$ui.FltLogLevel.SelectedItem
    $g.LogView.Refresh()
    $shown = @($ui.LogList.Items).Count
    $ui.TxtLogCount.Text = '{0} of {1} shown' -f $shown, (Format-MspkiGuiCount -Count $g.LogRows.Count -Singular 'line')
    $ui.TxtLogEmpty.Visibility = 'Collapsed'
    $ui.BtnLogOpenFolder.Visibility = 'Collapsed'
    if ($g.LogRows.Count -eq 0 -and [bool]$g.NoLogForRun) { $ui.TxtLogEmpty.Text = 'No log for this run: there is no run.log next to its results.json. The findings are complete without it.'; $ui.TxtLogEmpty.Visibility = 'Visible'; $ui.TxtLogCount.Text = 'No log for this run'; $ui.BtnLogOpenFolder.Visibility = 'Visible' }
    elseif ($g.LogRows.Count -eq 0) { $ui.TxtLogEmpty.Text = 'The log fills in while a run is in progress.'; $ui.TxtLogEmpty.Visibility = 'Visible' }
    elseif ($shown -eq 0) { $ui.TxtLogEmpty.Text = (Get-MspkiGuiNoMatchText -What 'log line'); $ui.TxtLogEmpty.Visibility = 'Visible' }
    if ($Scroll -and [bool]$ui.ChkFollow.IsChecked -and $shown -gt 0) { $ui.LogList.ScrollIntoView($ui.LogList.Items[$shown - 1]) }
}

function Update-MspkiGuiFilter {
    <#
    .SYNOPSIS
    Reads the filter controls, refreshes the Findings grid and shows how many findings match.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g.View) { return }
    $ui = $g.Ui
    $g.Filter.Text = [string]$ui.FltText.Text
    $g.Filter.Status = [string[]]@($g.Chips | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
    $g.Filter.Category = [string]$ui.FltCategory.SelectedItem
    $g.Filter.Confidence = [string]$ui.FltConfidence.SelectedItem
    $g.Filter.Severity = [string]$ui.FltSeverity.SelectedItem
    $g.Filter.FixOnly = [bool]$ui.ChipFix.IsChecked
    # FINISH-1 B4 (AUDIT-6A A6A-34): the row predicate is on the view only while a filter narrows the rows. Giving the view its
    # predicate (or taking it away) refreshes it once; with the predicate already there the rows are filtered again.
    $f = $g.Filter
    $active = Test-MspkiGuiRowFilterActive -Text ([string]$f.Text) -Status $f.Status -Category ([string]$f.Category) -Confidence ([string]$f.Confidence) -Severity ([string]$f.Severity) -FixOnly ([bool]$f.FixOnly) -Area ($null -ne $f.Area)
    if ($active) { $g.RowHit = Get-MspkiGuiRowHit -Rows $g.Rows -Filter $f; if ($null -eq $g.View.Filter) { $g.View.Filter = $g.FindingsPredicate } else { $g.View.Refresh() } }
    elseif ($null -ne $g.View.Filter) { $g.View.Filter = $null }
    $shown = [int]$ui.FindingsGrid.Items.Count
    $ui.TxtShowing.Text = Get-MspkiGuiShowingText -Shown $shown -Total $g.Rows.Count -Singular 'finding'
    if ($g.Filter.FixOnly) { $ui.TxtShowing.Text += ('{0}with a fix script for a confirmed cause' -f $script:MspkiGuiDot) }
    if ($null -ne $g.Filter.Area) { $ui.TxtShowing.Text += ('{0}{1}' -f $script:MspkiGuiDot, (Get-MspkiGuiAreaFilterText -AreaKey ([string]$g.Filter.Area.Key) -Score $g.Score)) }
    $ui.TxtGridEmpty.Visibility = 'Collapsed'
    $ui.BtnGridClear.Visibility = 'Collapsed'
    # GUI-7 W-11: nothing to export when no row is shown (the same rule as Copy on the other tables).
    $ui.BtnExport.IsEnabled = ($shown -gt 0)
    if ($g.Rows.Count -gt 0 -and $shown -eq 0) {
        $ui.TxtGridEmpty.Text = (Get-MspkiGuiNoMatchText -What 'finding')
        $ui.BtnGridClear.Visibility = 'Visible'
        $ui.TxtGridEmpty.Visibility = 'Visible'
    }
    elseif ($g.Rows.Count -eq 0) {
        $ui.TxtGridEmpty.Text = $(if ($null -eq $g.Data) { Get-MspkiGuiWaitText -What 'the findings' -Running ($null -ne $g.Run) -Arriving ([bool]$g.WaitArriving) } else { Get-MspkiGuiNoneText -What 'findings' -Own })
        $ui.TxtGridEmpty.Visibility = 'Visible'
    }
    Update-MspkiGuiFindingsFilterMode
}

function Update-MspkiGuiFindingsFilterMode {
    <#
    .SYNOPSIS
    FINISH-1 B2 (AUDIT-6A A6A-11): on a short window the filters of the Findings page are behind the "Filters" button, so that the grid
    shows eight findings or more; the button says how many filters are on. On a taller window the filters are on the page as before.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g) { return }
    $ui = $g.Ui
    if ($null -eq $ui.BtnFilters -or $null -eq $ui.FilterBlock -or $null -eq $ui.FindPanel) { return }
    $compact = Test-MspkiGuiFindingsCompact -PanelHeight ([double]$ui.FindPanel.ActualHeight)
    $btn = $(if ($compact) { 'Visible' } else { 'Collapsed' })
    $block = $(if (-not $compact -or [bool]$ui.BtnFilters.IsChecked) { 'Visible' } else { 'Collapsed' })
    if ([string]$ui.BtnFilters.Visibility -ne $btn) { $ui.BtnFilters.Visibility = $btn }
    if ([string]$ui.FilterBlock.Visibility -ne $block) { $ui.FilterBlock.Visibility = $block }
    $n = 0
    if ($null -ne $g.Chips) { $n += @($g.Chips | Where-Object { $_.IsChecked }).Count }
    foreach ($c in @('FltSeverity', 'FltCategory', 'FltConfidence')) { if ([int]$ui[$c].SelectedIndex -gt 0) { $n++ } }
    if ([bool]$ui.ChipFix.IsChecked) { $n++ }
    if ($null -ne $g.Filter -and $null -ne $g.Filter.Area) { $n++ }
    $t = Get-MspkiGuiFilterButtonText -Count $n
    if ([string]$ui.TxtFiltersBtn.Text -ne [string]$t.Text) {
        $ui.TxtFiltersBtn.Text = [string]$t.Text
        [System.Windows.Automation.AutomationProperties]::SetName($ui.BtnFilters, [string]$t.Name)
    }
}

function Clear-MspkiGuiFilter {
    <#
    .SYNOPSIS
    Resets every filter control on the Findings tab (and refreshes the grid).
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $ui.FltText.Text = ''
    $g.Filter.Area = $null
    foreach ($c in $g.Chips) { $c.IsChecked = $false }
    if ($null -ne $ui.ChipFix) { $ui.ChipFix.IsChecked = $false }
    foreach ($n in @('FltSeverity', 'FltCategory', 'FltConfidence')) { if ($null -ne $ui[$n].Items -and $ui[$n].Items.Count -gt 0) { $ui[$n].SelectedIndex = 0 } }
    Update-MspkiGuiFilter
}

function Show-MspkiGuiArea {
    <#
    .SYNOPSIS
    From an area bar on the Overview: opens the Findings page filtered to that area's categories ("Clear filters" removes it).
    #>
    [CmdletBinding()]
    param([string]$Tag)
    $g = $script:MspkiGui
    if (-not $Tag -or -not $Tag.StartsWith('area:')) { return }
    if ((Add-MspkiGuiPendingOpen -Page Findings -Kind Area -Value $Tag) -or $null -eq $g.View) { return }
    $area = @(Get-MspkiGuiScoreAreaList | Where-Object { $_.Key -eq $Tag.Substring(5) })[0]
    if ($null -eq $area) { return }
    Clear-MspkiGuiFilter
    $g.Filter.Area = $area
    Update-MspkiGuiFilter
    $g.Ui.Tabs.SelectedItem = $g.Ui.TabFindings
}

function Show-MspkiGuiAllActions {
    <#
    .SYNOPSIS
    "All actions": the Findings page filtered to every finding that needs attention (critical, failing, error, warning).
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ((Add-MspkiGuiPendingOpen -Page Findings -Kind AllActions) -or $null -eq $g.View) { return }
    Clear-MspkiGuiFilter
    foreach ($c in $g.Chips) { if ([string]$c.Tag -in @('Critical', 'Fail', 'Error', 'Warning')) { $c.IsChecked = $true } }
    Update-MspkiGuiFilter
    $g.Ui.Tabs.SelectedItem = $g.Ui.TabFindings
}

function New-MspkiGuiChip {
    <#
    .SYNOPSIS
    A status filter chip (toggle button with the status icon, name and count).
    #>
    [CmdletBinding()]
    param([string]$Status, [int]$Count)
    $w = $script:MspkiGui.Window
    $pill = Get-MspkiGuiStatusPill -Value $Status
    $chip = New-Object System.Windows.Controls.Primitives.ToggleButton
    $chip.Style = $w.FindResource('ChipToggle')
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'
    $ic = New-Object System.Windows.Controls.TextBlock
    $ic.FontFamily = $w.FindResource('F.Icons'); $ic.Text = $pill.Glyph; $ic.FontSize = 12
    $ic.Margin = New-Object System.Windows.Thickness(0, 0, 6, 0); $ic.VerticalAlignment = 'Center'
    $ic.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, (Get-MspkiGuiToneKey -Tone $pill.Tone))
    $tx = New-Object System.Windows.Controls.TextBlock
    $tx.Text = '{0}  {1}' -f $pill.Text, $Count
    $tx.VerticalAlignment = 'Center'
    [void]$sp.Children.Add($ic); [void]$sp.Children.Add($tx)
    $chip.Content = $sp
    $chip.Tag = $Status
    $chip.ToolTip = 'Show only {0} findings. Select several to combine them.' -f $pill.Text
    [System.Windows.Automation.AutomationProperties]::SetName($chip, ('{0} findings: {1}' -f $pill.Text, $Count))
    $chip.Add_Click({ Update-MspkiGuiFilter })
    return $chip
}

function Restore-MspkiGuiGridWidth {
    <#
    .SYNOPSIS
    GUI-9: gives a table's columns back the widths they are set to. When a window is made much smaller (maximised, then restored),
    the table first squeezes every column to its minimum to fit what it showed before; the page code then hides columns and sets the
    widths for the new size, but the table keeps the squeezed widths on screen: it stood at its minimum widths with badges and
    headers cut off and room left over beside them. Here every squeezed column gets its set width on screen again, when all of them
    fit; the column that takes the rest (star) is then worked out again. A width the user dragged is the set width and stays.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Grid)
    if ($null -eq $Grid -or $Grid -isnot [System.Windows.Controls.DataGrid] -or $Grid.ActualWidth -le 0) { return }
    $cols = @($Grid.Columns | Where-Object { $_.Visibility -eq [System.Windows.Visibility]::Visible })
    $squeezed = @($cols | Where-Object { $_.Width.IsAbsolute -and ([double]$_.Width.Value - [double]$_.ActualWidth) -gt 0.5 })
    if ($squeezed.Count -eq 0) { return }
    $need = 0.0
    foreach ($c in $cols) {
        if ($c.Width.IsAbsolute) { $need += [math]::Max([double]$c.Width.Value, [double]$c.MinWidth) }
        elseif ($c.Width.IsStar) { $need += [double]$c.MinWidth }
        else { $need += [double]$c.ActualWidth }
    }
    # The room of the columns: the table without its border and its vertical scroll bar.
    if ($need -gt ([double]$Grid.ActualWidth - 20)) { return }
    $pixel = [System.Windows.Controls.DataGridLengthUnitType]::Pixel
    foreach ($c in $squeezed) { $v = [double]$c.Width.Value; $c.Width = [System.Windows.Controls.DataGridLength]::new($v, $pixel, $v, $v) }
    foreach ($c in $cols) { if ($c.Width.IsStar) { $c.Width = [System.Windows.Controls.DataGridLength]::new([double]$c.Width.Value, [System.Windows.Controls.DataGridLengthUnitType]::Star) } }
}

function Register-MspkiGuiGridWidthGuard {
    <#
    .SYNOPSIS
    GUI-9: after a table's width changed, and after the page code and the table itself have settled their columns, the columns get
    the widths they are set to (Restore-MspkiGuiGridWidth).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Grids = @())
    foreach ($grid in $Grids) {
        if ($null -eq $grid) { continue }
        $grid.Add_SizeChanged({
                param($s, $e)
                if (-not $e.WidthChanged) { return }
                try { [void]$s.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, [System.Action[object]] { param($x) try { Restore-MspkiGuiGridWidth -Grid $x } catch { $null = $_ } }, $s) } catch { $null = $_ }
            })
    }
}

function Update-MspkiGuiGridColumns {
    <#
    .SYNOPSIS
    Sizes the Findings grid's columns to its width (Get-MspkiGuiGridColumnPlan): no horizontal scroll at any window size.
    #>
    [CmdletBinding()]
    param()
    $ui = $script:MspkiGui.Ui
    $w = [double]$ui.FindingsGrid.ActualWidth
    if ($w -le 0) { return }
    $p = Get-MspkiGuiGridColumnPlan -Width $w
    foreach ($n in @('Status', 'Target', 'Category', 'Severity', 'Confidence', 'ConfidenceIcon')) {
        $col = $ui['Col' + $n]
        if ($null -eq $col) { continue }
        $v = [double]$p.$n
        if ($v -le 0) { $col.Visibility = 'Collapsed' }
        else {
            $col.Visibility = 'Visible'
            if ($col.MinWidth -gt $v) { $col.MinWidth = $v }
            $col.Width = New-Object System.Windows.Controls.DataGridLength($v)
        }
    }
}

function Show-MspkiGuiFindingPane {
    <#
    .SYNOPSIS
    Fills the details pane of the Findings tab (null clears it).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Finding)
    $g = $script:MspkiGui
    $ui = $g.Ui
    Reset-MspkiGuiPaneNav -HostName 'FindingHost'
    if ($null -eq $Finding) { $ui.FindingHost.Content = Get-MspkiGuiEmptyPane; return }
    $ui.FindingHost.Content = Add-MspkiGuiPaneObject -Pane (Get-MspkiGuiFindingDetail -Finding $Finding) -Index $g.Index -Ids @($Finding.EntityIds | Where-Object { $_ })
}

function Show-MspkiGuiNodePane {
    <#
    .SYNOPSIS
    Fills the details pane of the Discovery map for one tree item, with links to the objects behind it.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Node)
    $g = $script:MspkiGui
    Reset-MspkiGuiPaneNav -HostName 'MapHost'
    $p = Get-MspkiGuiNodePane -Node $Node -RowById $g.RowById
    if ($null -ne $Node) { $p = Add-MspkiGuiPaneObject -Pane $p -Index $g.Index -Ids (Get-MspkiGuiNodeEntityId -Index $g.Index -Node $Node -RowById $g.RowById) }
    $g.MapPane = $p
    $g.Ui.MapHost.Content = $p
}

function Sync-MspkiGuiTreeSelection {
    <#
    .SYNOPSIS
    D-34: the Discovery map tree selects (and opens the branches down to) the item for the object the map's details pane now shows, without
    resetting the pane's trail. Does nothing when the tree has no item for that object.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if (-not $g.Nav.ContainsKey('MapHost') -or -not $g.Ui.MapTreePanel.IsVisible) { return }
    $t = @($g.Nav.MapHost.Trail)
    if ($t.Count -eq 0) { return }
    $roots = @($g.Ui.MapTree.ItemsSource)
    if ($roots.Count -eq 0) { return }
    if ($null -eq $g.TreePathMap -or -not [object]::ReferenceEquals($g.TreePathRoot, $roots[0])) { $g.TreePathMap = @{}; $g.TreePathRoot = $roots[0] }
    $path = @(Get-MspkiGuiTreeEntityPath -Index $g.Index -Root $roots[0] -Id ([string]$t[$t.Count - 1]) -RowById $g.RowById -Map $g.TreePathMap)
    if ($path.Count -eq 0) { return }
    $parent = $g.Ui.MapTree
    $g.TreeSyncing = $true
    try {
        for ($i = 0; $i -lt $path.Count; $i++) {
            $parent.UpdateLayout()
            $c = $parent.ItemContainerGenerator.ContainerFromItem($path[$i])
            if ($null -eq $c) { return }
            if ($i -lt $path.Count - 1) { $c.IsExpanded = $true; $parent = $c; continue }
            $c.IsSelected = $true
            $c.BringIntoView()
        }
    }
    finally { $g.TreeSyncing = $false }
}

function Reset-MspkiGuiPaneNav {
    <#
    .SYNOPSIS
    Forgets the object trail of one details pane (FindingHost, MapHost, ObjHost): called when the list or tree next to it changes selection.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$HostName)
    $script:MspkiGui.Nav[$HostName] = @{ Trail = [string[]]@(); Origin = $null; Return = $null }
}

function Show-MspkiGuiEntityPane {
    <#
    .SYNOPSIS
    Shows the object at the end of a pane's trail, with breadcrumbs and a Back link (to the previous object, or to the finding or map item
    the user came from).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$HostName)
    $g = $script:MspkiGui
    $nav = $g.Nav[$HostName]
    $t = @($nav.Trail)
    if ($t.Count -eq 0) { return }
    $origin = ''
    if ($null -ne $nav.Origin) {
        $origin = 'Back'
        if ($nav.Origin.Kind -eq 'Finding') { $origin = 'Back to the finding' }
        elseif ($nav.Origin.Kind -eq 'Node') { $origin = 'Back to the map item' }
    }
    $g.Ui[$HostName].Content = Get-MspkiGuiEntityPane -Index $g.Index -Id $t[$t.Count - 1] -RowById $g.RowById -Trail ([string[]]$t) -OriginText $origin
}

function Show-MspkiGuiCopiedMark {
    <#
    .SYNOPSIS
    Answers a copy button within a frame: its icon becomes a check mark with "Copied" for a moment, then returns.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $b = $g.LastClicked
    if ($null -eq $b -or $b -isnot [System.Windows.Controls.Button]) { return }
    $orig = $b.Content
    $origTip = $b.ToolTip
    $mark = New-Object System.Windows.Controls.StackPanel
    $mark.Orientation = 'Horizontal'; $mark.HorizontalAlignment = 'Center'
    $gl = New-Object System.Windows.Controls.TextBlock
    $gl.Style = $g.Window.FindResource('CmdGlyph'); $gl.Text = [string][char]0xE73E; $gl.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'B.GoodFore'); $gl.Margin = New-Object System.Windows.Thickness(0)
    [void]$mark.Children.Add($gl)
    $b.Content = $mark
    $b.ToolTip = 'Copied to the clipboard'
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(1400)
    $state = @{ Button = $b; Content = $orig; Tip = $origTip; Timer = $timer }
    $timer.Tag = $state
    $timer.Add_Tick({ param($s, $e) $st = $s.Tag; $s.Stop(); try { $st.Button.Content = $st.Content; $st.Button.ToolTip = $st.Tip } catch { $null = $_ } })
    $timer.Start()
}

function Invoke-MspkiGuiPaneCommand {
    <#
    .SYNOPSIS
    Handles a click inside a details pane by the button's Tag: Copy, Back, "ent:<id>" (open a related object), "crumb:<n>" (jump back
    along the trail) or a finding id (open the finding in the same pane, with Back to where the user was).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$HostName, [AllowEmptyString()][string]$Tag)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $c = $ui[$HostName].Content
    if (-not $Tag -or $null -eq $c) { return }
    if (-not $g.Nav.ContainsKey($HostName)) { Reset-MspkiGuiPaneNav -HostName $HostName }
    $nav = $g.Nav[$HostName]
    if ($Tag -eq 'Copy') { if ($c.CopyText -and (Set-MspkiGuiClipboard -Text $c.CopyText)) { Show-MspkiGuiCopiedMark }; return }
    # GUI-7 Priority 3c (D34): 'Open your watch-list' in the card that explains a listed-address confirmation.
    if ($Tag -eq 'watchlist:') { Show-MspkiGuiWatchList; return }
    # GUI-10: the one quick look of "Several causes fit" is copied as text, like a check: the user takes the look; nothing here does.
    if ($Tag -eq 'copylook:') {
        $look = ''
        if ($null -ne $c.PSObject.Properties['DiagGuide'] -and $null -ne $c.DiagGuide) { $look = [string]$c.DiagGuide.Look }
        if ($look -and (Set-MspkiGuiClipboard -Text $look)) { Show-MspkiGuiCopiedMark }
        return
    }
    # GUI-2 Part B: "Open fix script" in a finding's fix card. The screen SHOWS the proven script of that catalog entry; nothing is run.
    if ($Tag.StartsWith('fix:')) {
        $fid = [string]$c.Id
        if ($fid -and $g.RowById.ContainsKey($fid)) { [void](Open-MspkiGuiFixSheet -Finding $g.RowById[$fid].Finding -EntryId $Tag.Substring(4)) }
        return
    }
    # The guided walkthrough (GX3). A check is only ever COPIED, so that the user can run it themselves where they choose; nothing in the
    # window executes it. (tests\GuiWalkthrough.Tests.ps1 checks this function's code.)
    if ($Tag -match '^(copycheck|copychecks|copyfix|copysource|toggle):') {
        $parts = $Tag.Split(':')
        $kind = $parts[0]
        if ($kind -eq 'copysource') {
            $s = @($c.DiagSourceItems)[[int]$parts[1]]
            if ($null -ne $s -and (Set-MspkiGuiClipboard -Text ([string]$s.Url))) { Show-MspkiGuiCopiedMark }
            return
        }
        $cause = @($c.DiagCauses | Where-Object { [string]$_.Rank -eq $parts[1] })[0]
        if ($null -eq $cause) { return }
        switch ($kind) {
            'copychecks' { if (Set-MspkiGuiClipboard -Text ([string]$cause.ChecksCopyText)) { Show-MspkiGuiCopiedMark } }
            'copycheck' { $chk = @($cause.Checks)[[int]$parts[2]]; if ($null -ne $chk -and (Set-MspkiGuiClipboard -Text ([string]$chk.Text))) { Show-MspkiGuiCopiedMark } }
            'copyfix' { if (Set-MspkiGuiClipboard -Text ([string]$cause.FixText)) { Show-MspkiGuiCopiedMark } }
            'toggle' { if ($null -ne $g.CheckState) { [void](Switch-MspkiGuiCheckedKey -State $g.CheckState -FindingId ([string]$c.Id) -Key ('{0}:{1}' -f $parts[1], $parts[2]) -AllowedRoot $g.OutputRoot) } }
        }
        return
    }
    if ($Tag -eq 'Back') {
        if ($null -ne $nav.Return) { $ui[$HostName].Content = $nav.Return; $nav.Return = $null; return }
        if (@($nav.Trail).Count -gt 1) { $nav.Trail = Step-MspkiGuiTrail -Trail $nav.Trail -Action Back; Show-MspkiGuiEntityPane -HostName $HostName; if ($HostName -eq 'MapHost') { Sync-MspkiGuiMapSelection; Sync-MspkiGuiTreeSelection } elseif ($HostName -eq 'TimelineHost') { Sync-MspkiGuiTimelineSelection }; return }
        if ($null -ne $nav.Origin) { $ui[$HostName].Content = $nav.Origin; $nav.Origin = $null; $nav.Trail = [string[]]@() }
        return
    }
    if ($Tag.StartsWith('ent:')) {
        if (@($nav.Trail).Count -eq 0 -and $c.Kind -ne 'Entity') { $nav.Origin = $c }
        $nav.Return = $null
        $nav.Trail = Step-MspkiGuiTrail -Trail $nav.Trail -Action Push -Id $Tag.Substring(4)
        Show-MspkiGuiEntityPane -HostName $HostName
        if ($HostName -eq 'MapHost') { Sync-MspkiGuiTreeSelection }
        return
    }
    if ($Tag.StartsWith('crumb:')) {
        $nav.Return = $null
        $nav.Trail = Step-MspkiGuiTrail -Trail $nav.Trail -Action Crumb -Index ([int]$Tag.Substring(6))
        Show-MspkiGuiEntityPane -HostName $HostName
        if ($HostName -eq 'MapHost') { Sync-MspkiGuiMapSelection; Sync-MspkiGuiTreeSelection } elseif ($HostName -eq 'TimelineHost') { Sync-MspkiGuiTimelineSelection }
        return
    }
    if ($g.RowById.ContainsKey($Tag)) {
        $back = 'Back'
        if ($c.Kind -eq 'Entity') { $back = 'Back to {0}' -f $c.Title }
        elseif ($c.Kind -eq 'Node') { $back = 'Back to the map item' }
        $nav.Return = $c
        $f = $g.RowById[$Tag].Finding
        $ui[$HostName].Content = Add-MspkiGuiPaneObject -Pane (Get-MspkiGuiFindingDetail -Finding $f -CanGoBack $true -BackText $back) -Index $g.Index -Ids @($f.EntityIds | Where-Object { $_ })
    }
}

function Update-MspkiGuiObjectFilter {
    <#
    .SYNOPSIS
    Applies the search box, type filter and "needs attention" switch of the Objects page and updates its count and empty text.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.ObjView) { $ui.TxtObjShowing.Text = ''; return }
    $g.ObjFilter.Text = [string]$ui.FltObj.Text
    $g.ObjFilter.Type = [string]$ui.FltObjType.SelectedItem
    $g.ObjFilter.Attention = [bool]$ui.ChkObjAttention.IsChecked
    $of = $g.ObjFilter
    $active = ([bool]$of.Attention -or [bool](([string]$of.Text).Trim()) -or ([string]$of.Type -and [string]$of.Type -ne 'All'))
    if ($active) { $g.ObjHit = Get-MspkiGuiObjectHit -Rows $g.ObjRows -Text ([string]$of.Text) -Type ([string]$of.Type) -AttentionOnly:([bool]$of.Attention); if ($null -eq $g.ObjView.Filter) { $g.ObjView.Filter = $g.ObjPredicate } else { $g.ObjView.Refresh() } }
    elseif ($null -ne $g.ObjView.Filter) { $g.ObjView.Filter = $null }
    $shown = $ui.ObjList.Items.Count
    $total = @($g.ObjRows).Count
    $ui.TxtObjShowing.Text = Get-MspkiGuiShowingText -Shown $shown -Total $total -Singular 'object'
    if ($shown -eq 0 -and $total -gt 0) { $ui.TxtObjEmpty.Text = ((Get-MspkiGuiNoMatchText -What 'object') + ' Clear the filters to see every object.'); $ui.TxtObjEmpty.Visibility = 'Visible' }
    elseif ($total -gt 0) { $ui.TxtObjEmpty.Visibility = 'Collapsed' }
}

function Clear-MspkiGuiObjectFilter {
    [CmdletBinding()]
    param()
    $ui = $script:MspkiGui.Ui
    $ui.FltObj.Text = ''
    if ($null -ne $ui.FltObjType.Items -and $ui.FltObjType.Items.Count -gt 0) { $ui.FltObjType.SelectedIndex = 0 }
    $ui.ChkObjAttention.IsChecked = $false
    Update-MspkiGuiObjectFilter
}

function Show-MspkiGuiObject {
    <#
    .SYNOPSIS
    Opens one object on the Objects page: selects it in the list (clearing the filters when they hide it) and shows its details.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Id)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if (Add-MspkiGuiPendingOpen -Page Objects -Kind Object -Value $Id) { return }
    $ui.Tabs.SelectedItem = $ui.TabObjects
    $row = @($g.ObjRows | Where-Object { $_.Id -eq $Id }) | Select-Object -First 1
    if ($null -ne $row) {
        $f = $g.ObjFilter
        if (-not (Test-MspkiGuiObjectFilter -Row $row -Text $f.Text -Type $f.Type -AttentionOnly:([bool]$f.Attention))) { Clear-MspkiGuiObjectFilter }
        $ui.ObjList.SelectedItem = $row
        $ui.ObjList.ScrollIntoView($row)
        return
    }
    Reset-MspkiGuiPaneNav -HostName 'ObjHost'
    $g.Nav.ObjHost.Trail = [string[]]@($Id)
    Show-MspkiGuiEntityPane -HostName 'ObjHost'
}

function Open-MspkiGuiServiceItem {
    <#
    .SYNOPSIS
    From the PKI services page: opens a service (Tag "ent:<id>") or a finding (its id) in the details pane next to the list.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Tag)
    $g = $script:MspkiGui
    if (-not $Tag) { return }
    Reset-MspkiGuiPaneNav -HostName 'SvcHost'
    if ($Tag.StartsWith('ent:')) { $g.Nav.SvcHost.Trail = [string[]]@($Tag.Substring(4)); Show-MspkiGuiEntityPane -HostName 'SvcHost'; return }
    if ($g.RowById.ContainsKey($Tag)) {
        $f = $g.RowById[$Tag].Finding
        $g.Ui.SvcHost.Content = Add-MspkiGuiPaneObject -Pane (Get-MspkiGuiFindingDetail -Finding $f) -Index $g.Index -Ids @($f.EntityIds | Where-Object { $_ })
    }
}

function Show-MspkiGuiObjectsOfType {
    <#
    .SYNOPSIS
    From an Overview tile: the Objects page filtered to one object type (an entity type name such as CA or Template).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Type)
    $ui = $script:MspkiGui.Ui
    if (Add-MspkiGuiPendingOpen -Page Objects -Kind ObjectType -Value $Type) { return }
    Clear-MspkiGuiObjectFilter
    $label = (Get-MspkiGuiEntityTypeInfo -Type $Type).Label
    $idx = @($ui.FltObjType.Items).IndexOf($label)
    if ($idx -ge 0) { $ui.FltObjType.SelectedIndex = $idx }
    Update-MspkiGuiObjectFilter
    $ui.Tabs.SelectedItem = $ui.TabObjects
    if ($ui.ObjList.Items.Count -gt 0) { $ui.ObjList.SelectedIndex = 0 }
}

function Clear-MspkiGuiResult {
    <#
    .SYNOPSIS
    Empties every results view (used when a new run starts and before results are loaded) and shows the welcome state.
    -Arriving: results are about to be put on the pages (the pages say so until theirs are there; GUI-10).
    #>
    [CmdletBinding()]
    param([switch]$Arriving)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $g.WaitArriving = [bool]$Arriving
    $g.PendingOpen = $null; Clear-MspkiGuiHeadNote -Kind Run
    $g.Data = $null; $g.Summary = $null; $g.Rows = (New-Object 'System.Collections.Generic.List[object]'); $g.View = $null; $g.RowById = @{}; $g.MapPane = $null
    $g.Chips = @()
    $ui.FindingsGrid.ItemsSource = $null
    $ui.BtnExport.IsEnabled = $false
    $ui.ChipList.ItemsSource = $null
    $ui.MapTree.ItemsSource = $null
    $ui.MapHost.Content = Get-MspkiGuiEmptyPane -Text 'Select an object on the map, or an item in the tree, to see what was found and why.'
    $ui.FindingHost.Content = Get-MspkiGuiEmptyPane
    foreach ($h in @('FindingHost', 'MapHost', 'ObjHost', 'SvcHost', 'PkiHost')) { Reset-MspkiGuiPaneNav -HostName $h }
    Reset-MspkiGuiPkiPage
    Reset-MspkiGuiQuantumPage
    try { Reset-MspkiGuiMigrationPage } catch { $null = $_ }
    $ui.SvcList.ItemsSource = $null; $ui.SvcList2.ItemsSource = $null; $g.SvcCards = @(); $g.SvcColumns = 0
    $ui.SvcHost.Content = Get-MspkiGuiEmptyPane -Text 'Select a service or a finding to see its details.'
    $ui.TxtSvcSummary.Text = ''
    $ui.TxtSvcEmpty.Visibility = 'Visible'
    $g.Index = $null; $g.ObjRows = @(); $g.ObjView = $null
    $ui.ObjList.ItemsSource = $null
    $ui.ObjHost.Content = Get-MspkiGuiEmptyPane -Text 'Select an object to see where it exists, where it is missing and what it is linked to.'
    $ui.FltObj.Text = ''
    $ui.FltObjType.ItemsSource = @('All'); $ui.FltObjType.SelectedIndex = 0
    $ui.ChkObjAttention.IsChecked = $false
    $ui.TxtObjShowing.Text = ''
    $ui.TxtObjEmpty.Visibility = 'Visible'
    foreach ($n in @('KpiList', 'TileList', 'SevTileList', 'CaList', 'CoverageList', 'CoverageOkList', 'ActionList')) { $ui[$n].ItemsSource = $null }
    if ($null -ne $g.Storyboard) { try { $g.Storyboard.Stop($ui.PanelResults); $g.Storyboard.Remove($ui.PanelResults) } catch { $null = $_ } }
    $g.Storyboard = $null; $g.MapModel = $null; $g.MapDrawn = $null; $g.MapDrawnWidth = 0; $g.MapAnimatePending = $false; $g.Score = $null; $g.Actions = $null
    $g.Live = $null; $g.ActionsExpanded = $false; $g.CheckState = $null; $g.PaletteItems = @()
    $ui.MapCanvas.Children.Clear()
    $ui.AreaPanel.Children.Clear()
    $ui.TxtNoSeverity.Visibility = 'Collapsed'
    $ui.ExpCoverageOk.Visibility = 'Collapsed'
    $ui.PanelResults.Visibility = 'Collapsed'
    $ui.PanelWelcome.Visibility = 'Visible'
    Set-MspkiGuiHeroMode -Mode Results
    $ui.WelcomeError.Visibility = 'Collapsed'; $ui.WelcomeSteps.Visibility = 'Visible'
    $ui.TxtNote.Visibility = 'Collapsed'
    $ui.TxtShowing.Text = ''
    $ui.TxtTabFindings.Text = ''
    $ui.TxtMapCount.Text = ''
    $ui.TxtGridEmpty.Visibility = 'Visible'
    $ui.FltText.Text = ''
    foreach ($n in @('FltSeverity', 'FltCategory', 'FltConfidence')) { $ui[$n].ItemsSource = @('All'); $ui[$n].SelectedIndex = 0 }
    $ui.ChkGroup.IsChecked = $false
    $g.Filter.Text = ''; $g.Filter.Status = @(); $g.Filter.Category = ''; $g.Filter.Confidence = ''; $g.Filter.Severity = ''; $g.Filter.Area = $null; $g.Filter.FixOnly = $false
    $g.FixMap = @{}; $g.FixStates = $null
    if ($null -ne $ui.ChipFix) { $ui.ChipFix.IsChecked = $false; $ui.ChipFix.Visibility = 'Collapsed' }
    if ($null -ne $ui.FixLayer) { [void](Close-MspkiGuiFixSheet) }
    # GUI-7 Priority 3: a sheet shows what the old results held; the read-only bar goes with them.
    if ($null -ne $ui.SheetLayer) { try { [void](Close-MspkiGuiSheet) } catch { $null = $_ } }
    if ($null -ne $ui.ReadOnlyBar) { $ui.ReadOnlyBar.Visibility = 'Collapsed' }
    $ui.BtnOpenReport.IsEnabled = $false
    $ui.BtnOpenReport.ToolTip = 'Open the HTML report of the run on show'
    if ($null -ne $g.MapQueue) { Reset-MspkiGuiMapPage }
    Reset-MspkiGuiTimelinePage
    Reset-MspkiGuiHistoryPage
    # GUI-10: every page that waits says the same, and says that a run is going on when one is.
    Set-MspkiGuiGlance -Mission $null
    Update-MspkiGuiWaitingPage
    # D-35: no count before the first result.
    $ui.TxtCount.Text = ''
    $ui.CountBlock.Visibility = 'Collapsed'
    $ui.TxtOutputPath.Text = (Format-MspkiGuiShownPath -Path $g.OutputRoot)
    $ui.TxtOutputPath.ToolTip = (Format-MspkiGuiShownPath -Path $g.OutputRoot)
    # GUI-10 (first display): when results are about to be shown, the header gets its summary a few lines later in the same step
    # and the welcome card is hidden again at once, so neither is worked out here for nothing.
    if ($Arriving) { return }
    [void](Update-MspkiGuiHeader -Summary $null)
    $c = Get-MspkiGuiContext -Summary $null
    # GUI-8 (D69): the line names the exact right the extra checks need.
    $ui.TxtWelcomeContext.Text = 'This window runs as {0} ({1}). Administrator rights are not required. A few extra checks read settings on a CA server and need {3}; without it they say so and everything else still runs. Output goes to: {2}' -f `
        $c.Items[3].Value, $c.Badge.Text.ToLowerInvariant(), (Format-MspkiGuiShownPath -Path $g.OutputRoot), (Get-MspkiGuiRightPhrase -Kind LocalAdmin -Role 'that CA server')
}

function Show-MspkiGuiResult {
    <#
    .SYNOPSIS
    Shows a run (live or loaded from results.json) in the Summary, Findings and Discovery Map tabs.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Data,
        [string]$Banner = '',
        # B-9 (test round 0): after a live run the Overview is built at once and the other pages one by one at background priority, so the
        # window keeps answering while they are built. Without it every page is built before this returns (opening a file, tests).
        [switch]$Defer,
        # FIX-6 D5: what runs once the Overview is on screen (the end of a live run: status line, toast); arguments of Complete-MspkiGuiRunShown.
        [hashtable]$After = $null,
        # FIX-6 D5: the Overview's pure part, worked out by the background worker (Invoke-MspkiGuiStageJob, Stage Overview).
        $Prepared = $null,
        [int]$Generation = 0
    )
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($Defer -and $null -eq $Prepared) {
        # FIX-6 D5: a two-step hand-over. The graph index, the summary, the score and the actions held the window's thread for about
        # 1.4 s on a large run; the worker works them out now, and the answer is applied when it arrives (Complete-MspkiGuiStageJob).
        # A newer show drops the answer for this one. What is on screen stays until then.
        $g.ShowGeneration = 1 + [int]$g.ShowGeneration
        $gen = [int]$g.ShowGeneration
        $g.ShowPending = @{ Gen = $gen; Data = $Data; Banner = $Banner; After = $After }
        Request-MspkiGuiMapJob -Kind Stage -Options @{ Stage = 'Overview'; ShowGen = $gen; Data = $Data }
        return
    }
    # FIX-7 (V1-06): a show made here supersedes one still waiting for the worker; its late answer is then dropped.
    # GUI-9: the same when the earlier show's Overview is on screen but the end of its run has not been said yet (the step
    # "Overview/finish" below is dropped by this newer show).
    if ($null -eq $Prepared -and ($null -ne $g.ShowPending -or [int]$g.ShowAfterPending -gt 0)) {
        $g.ShowPending = $null; $g.ShowAfterPending = 0
        if ([string]$g.Ui.TxtStage.Text -eq 'Working out the results...') { Set-MspkiGuiState -Text 'Ready. The results on screen were replaced before the earlier ones were shown.' -State Ready }
    }
    Clear-MspkiGuiResult -Arriving
    $g.Data = $Data
    $g.CheckState = New-MspkiGuiCheckState -ResultsPath ([string]$Data.ResultsPath) -AllowedRoot $g.OutputRoot
    $findings = @($Data.Findings | Where-Object { $null -ne $_ })
    $graph = $null
    if ($null -ne $Data.PSObject.Properties['Graph']) { $graph = $Data.Graph }
    $g.Index = $(if ($null -ne $Prepared) { $Prepared.Index } else { New-MspkiGuiGraphIndex -Graph $graph -Findings $findings })

    # Summary
    $s = $(if ($null -ne $Prepared) { $Prepared.Summary } else { Get-MspkiGuiSummary -RunInfo $Data.RunInfo -Inventory $Data.Inventory -Findings $findings -ExitCode $Data.ExitCode -Graph $Data.Graph })
    $g.Summary = $s
    [void](Update-MspkiGuiHeader -Summary $s)
    $h = $s.Health
    $ui.Banner.DataContext = $h
    $ui.BannerGlyph.Text = $h.Glyph
    Set-MspkiGuiHeadlineText -Text ([string]$h.Title)
    $ui.BannerText.Text = $h.Text
    # D-36: the exit code is for scripts; people see it in the run details tooltip.
    $ui.BannerMeta1.Text = ''
    $ui.BannerMetaLine.ToolTip = 'Exit code for scripts: {0}' -f $(if ($s.ExitCode) { $s.ExitCode } else { [string][char]0x2014 })
    $ui.BannerMeta2.Text = '{0}{1}' -f $(if ($s.RunState) { $s.RunState } else { 'State unknown' }), $(if ($s.Duration) { ' in ' + $s.Duration } else { '' })
    $sd = ConvertTo-MspkiGuiDateTime -Value $s.Started
    $ui.BannerMeta3.Text = 'Started: {0}' -f $(if ($null -ne $sd) { Format-MspkiGuiTime -Value $sd } else { [string][char]0x2014 })
    $ui.TxtTotal.Text = 'Findings ({0} in total)' -f $s.Total
    $ui.KpiList.ItemsSource = @($s.Kpis)
    $ui.TileList.ItemsSource = @($s.Tiles)
    $ui.SevTileList.ItemsSource = @($s.SeverityTiles)
    $hasSeverity = (@($s.SeverityTiles | Where-Object { $_.Status -ne 'Information' -and $_.Count -gt 0 }).Count -gt 0)
    $ui.SevTileList.Visibility = $(if ($hasSeverity) { 'Visible' } else { 'Collapsed' })
    $ui.TxtNoSeverity.Visibility = $(if ($hasSeverity) { 'Collapsed' } else { 'Visible' })
    if ($null -eq $Prepared) {
        foreach ($card in @($s.CAs)) {
            $cid = @(Find-MspkiGuiEntityId -Index $g.Index -Name ([string]$card.Name) -Type 'CA') | Select-Object -First 1
            $card | Add-Member -NotePropertyName Tag -NotePropertyValue $(if ($cid) { 'ent:' + $cid } else { '' }) -Force
            $card | Add-Member -NotePropertyName Place -NotePropertyValue '' -Force
        }
    }
    $ui.CaList.ItemsSource = @($s.CAs)
    $ui.BtnOpenHierarchy.Visibility = 'Collapsed'
    # B1: a results file that carries the hierarchy orders the cards at once; an older file gets it when the page's data arrives from the worker.
    if ($null -ne $Data.Inventory -and $null -ne $Data.Inventory.PSObject.Properties['Hierarchy'] -and $null -ne $Data.Inventory.Hierarchy) { try { Set-MspkiGuiCaCardPlace -Hierarchy $Data.Inventory.Hierarchy } catch { $null = $_ } }
    $ui.TxtNoCa.Visibility = $(if (@($s.CAs).Count -eq 0) { 'Visible' } else { 'Collapsed' })
    $ui.TxtNoCa.Text = $(if (Test-MspkiGuiAdRead -Data $Data) { 'No Enterprise CA was found in this run.' } else { Get-MspkiGuiAdNotReadText -Data $Data -WithAdvice })
    $ui.TxtCoverage.Text = $s.Coverage.Text
    $ui.CoverageList.ItemsSource = @($s.Coverage.Attention)
    $ui.CoverageOkList.ItemsSource = @($s.Coverage.Succeeded)
    $ui.TxtCoverageOk.Text = $s.Coverage.SucceededText
    $ui.ExpCoverageOk.Visibility = $(if (@($s.Coverage.Succeeded).Count -gt 0) { 'Visible' } else { 'Collapsed' })
    # GUI-2 (REVIEW-GUI-1 O5): each limit on a line of its own in a readable measure, not one wall across the card.
    $ui.LimitsList.ItemsSource = [string[]]@($s.Limits | Where-Object { $_ })
    $ui.PanelLimits.Visibility = $(if (@($s.Limits | Where-Object { $_ }).Count -gt 0) { 'Visible' } else { 'Collapsed' })
    $ui.PanelWelcome.Visibility = 'Collapsed'
    $ui.PanelResults.Visibility = 'Visible'

    # Buttons, folder and notes
    # GUI-10 (first display): in a deferred show the report button and the two planning pages' "follow the results" marks are set in
    # a later short step ("Overview/offer"), not in this one: they are not part of what the eye reads first, and this step is the
    # longest of the show. The read-only bar stays here (the line that says why fix scripts are off is never late).
    $late = ($Defer -and $null -ne $Prepared -and $Generation -gt 0)
    $loadedNow = [bool]$g.NoteIsLoaded
    if (-not $late) { Update-MspkiGuiReportButton }
    $where = [string]$Data.OutputFolder
    if (-not $where) { $where = $g.OutputRoot }
    $ui.TxtOutputPath.Text = (Format-MspkiGuiShownPath -Path $where)
    $ui.TxtOutputPath.ToolTip = (Format-MspkiGuiShownPath -Path $where)
    $notes = New-Object 'System.Collections.Generic.List[string]'
    if ($Banner) { $notes.Add($Banner) }
    # A partial run is already called out in the health banner (text and state), so it gets no second note here.
    if ($notes.Count -gt 0) {
        # GUI-1 (review R7): the one line that must be read does not carry a file path; the path is its tooltip (and the status bar shows the folder).
        $noteText = ($notes -join ' ')
        $pm = [regex]::Match($noteText, ' \(([^()]+\.json)\)\.')
        if ($pm.Success) { $noteText = $noteText.Replace($pm.Value, '.'); $ui.TxtNote.ToolTip = 'Results file: ' + $pm.Groups[1].Value } else { $ui.TxtNote.ToolTip = $null }
        $ui.TxtNote.Text = $noteText; $ui.TxtNote.Visibility = 'Visible'
    }
    # GUI-7 Priority 3b (D27, D28): the read-only bar over every page carries 'Run the check now' and the line about fix scripts, so
    # the Overview's own note only says which run this is.
    $ui.BtnNoteRun.Visibility = 'Collapsed'
    try { Update-MspkiGuiReadOnlyBar -Loaded ([bool]$g.NoteIsLoaded) -RunInfo $Data.RunInfo } catch { $null = $_ }
    # GUI-8: the Quantum Readiness page follows the results on show (built when it is opened); the Overview's line follows now.
    if (-not $late) { try { Set-MspkiGuiQuantumStale -Loaded:$loadedNow } catch { $null = $_ } }
    # MIG-GUI: the planner's page follows the results on show too (emptied here; its servers are asked for in the last step of the show).
    if (-not $late) { try { Set-MspkiGuiMigrationStale -Loaded:$loadedNow } catch { $null = $_ } }
    # D-02: an earlier run says so in the headline too ("As of <when>").
    $g.ShownAsOf = ''
    if ([bool]$g.NoteIsLoaded -and $null -ne $Data.RunInfo) { $asOf = ConvertTo-MspkiGuiDateTime -Value $Data.RunInfo.StartedUtc; if ($null -ne $asOf) { $g.ShownAsOf = Format-MspkiGuiTime -Value $asOf } }
    $g.NoteIsLoaded = $false
    if ($s.Duration) { $ui.TxtElapsed.Text = 'Took {0}' -f $s.Duration } else { $ui.TxtElapsed.Text = '' }

    if ($Defer -and $null -ne $Prepared -and $Generation -gt 0) {
        # GUI-9 (CHECK-3B C3B-20): the worker's answer is put on screen in short steps, not in one. In a new window the one step took
        # about 280 ms (the first use of the score, the actions and the notice costs about 200 ms once) and the window took no input
        # for about 350 ms. Now the banner, the numbers and the cards above are one step; the score is the next; then the actions, the
        # headline and the map request; then the tour offer; then the end of the run (status line, notice) and the other pages. Input
        # and drawing come between the steps (they are queued at background priority), and a newer show drops what is left of this one.
        $g.StageMs = @{}; $g.StageSteps = New-Object System.Collections.ArrayList
        $g.ShowAfterPending = $(if ($null -ne $After) { $Generation } else { 0 })
        # Until the score step: after a run the ring still says "100 % checked" under the badge "Checking". In a window that has shown
        # no score yet (a results file opened first) the badge and the link to all actions have nothing to say: they wait for their step.
        if ($null -eq $ui.ScoreBand.Content) { $ui.ScoreBand.Visibility = 'Hidden'; $ui.BtnAllActions.Visibility = 'Collapsed' }
        Add-MspkiGuiStageStep -Stage 'Overview' -Name score -Generation $Generation -Argument @($Data, $Prepared.Mission) -Step {
            param($a)
            Update-MspkiGuiMission -Data $a[0] -Animate -Prepared $a[1] -Part Score
        }
        Add-MspkiGuiStageStep -Stage 'Overview' -Name mission -Generation $Generation -Argument @($Data, $Prepared.Mission) -Step {
            param($a)
            Update-MspkiGuiMission -Data $a[0] -Animate -Prepared $a[1] -Part Rest
            Request-MspkiGuiExplainUpdate
        }
        Add-MspkiGuiStageStep -Stage 'Overview' -Name offer -Generation $Generation -Argument $loadedNow -Step {
            param($wasLoaded)
            # GUI-10: the report button and the two planning pages' marks, moved here from the first step (the lightest step).
            Update-MspkiGuiReportButton
            try { Set-MspkiGuiQuantumStale -Loaded:([bool]$wasLoaded) } catch { $null = $_ }
            try { Set-MspkiGuiMigrationStale -Loaded:([bool]$wasLoaded) } catch { $null = $_ }
            Request-MspkiGuiTourOffer
        }
        Add-MspkiGuiStageStep -Stage 'Overview' -Name finish -Generation $Generation -Argument @($After, $Generation) -Step {
            param($a)
            # History (GX8): the run on show changed. Then the end of a live run, and the other pages one by one.
            Set-MspkiGuiHistoryStale
            $script:MspkiGui.ShowAfterPending = 0
            if ($null -ne $a[0]) { $after = $a[0]; Complete-MspkiGuiRunShown @after }
            Start-MspkiGuiDeferredStage -Stage 'Findings' -Generation ([int]$a[1])
            Request-MspkiGuiExplainUpdate
        }
        return
    }

    # Mission control: score, areas, what to do next, and the discovery map (built on screen once the Overview has a size).
    Update-MspkiGuiMission -Data $Data -Animate -Prepared $(if ($null -ne $Prepared) { $Prepared.Mission } else { $null })
    Request-MspkiGuiExplainUpdate
    Request-MspkiGuiTourOffer

    # History (GX8): the run on show changed; the list and the comparison follow it when the page is shown.
    Set-MspkiGuiHistoryStale

    # FIX-6 D5: the end of a live run (status line, toast) once its Overview is on screen.
    if ($null -ne $After) { Complete-MspkiGuiRunShown @After }

    # The other pages, in an order where each step has what it needs (the Timeline uses the finding rows). A newer result cancels the rest.
    # A deferred show already took its generation when it asked the worker for the Overview.
    if ($Generation -gt 0) { $gen = $Generation }
    else { $g.ShowGeneration = 1 + [int]$g.ShowGeneration; $gen = $g.ShowGeneration }
    if ($Defer) {
        # FIX-5 B5: the heavy part of each page in the background worker, applied in short steps (Start-MspkiGuiDeferredStage).
        $g.StageMs = @{}; $g.StageSteps = New-Object System.Collections.ArrayList
        Start-MspkiGuiDeferredStage -Stage 'Findings' -Generation $gen
    }
    else {
        foreach ($stage in @('Findings', 'Tree', 'Objects', 'Services', 'Timeline', 'Pki')) { Invoke-MspkiGuiResultStage -Stage $stage -Generation $gen }
        $g.ShowDone = $gen
    }
    # A5-23: Explain mode covers the pages that were just built page by page (queued behind them).
    Request-MspkiGuiExplainUpdate
}

function Invoke-MspkiGuiResultStage {
    <#
    .SYNOPSIS
    Builds one page of the results on show (B-9): Findings, Tree (the discovery tree), Objects (with the command palette index), Services or
    Timeline. Does nothing when a newer result was shown since it was queued.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][ValidateSet('Findings', 'Tree', 'Objects', 'Services', 'Timeline', 'Pki')][string]$Stage, [int]$Generation = 0)
    $g = $script:MspkiGui
    if ($null -eq $g -or $null -eq $g.Data -or ($Generation -and [int]$g.ShowGeneration -ne $Generation)) { return }
    $ui = $g.Ui
    $Data = $g.Data
    $findings = @($Data.Findings | Where-Object { $null -ne $_ })
    # AUDIT-5 A5-28: how long each stage held the window's thread, kept for the tests (an absolute budget per stage) and for diagnosis.
    $stageSw = [System.Diagnostics.Stopwatch]::StartNew()
    if ($null -eq $g.StageMs) { $g.StageMs = @{} }
    switch ($Stage) {
        'Findings' {
            # FIX-5 B5: the same three steps the deferred show applies one by one (the rows themselves come from the background worker there).
            Set-MspkiGuiFindingsRows -Rows (ConvertTo-MspkiGuiRowList -Findings $findings)
            Set-MspkiGuiFindingsFilters
            Complete-MspkiGuiFindingsPage
        }
        'Tree' {
            $tree = Get-MspkiDiscoveryTree -Inventory $Data.Inventory -Findings $findings -RunInfo $Data.RunInfo
            $root = ConvertTo-MspkiGuiTreeNode -Node $tree
            Set-MspkiGuiTreeRoot -Root $root -Count (Get-MspkiGuiNodeCount -Node $root)
        }
        'Objects' {
            $objRows = @(Get-MspkiGuiObjectList -Index $g.Index -RowById $g.RowById)
            Set-MspkiGuiObjectsData -ObjRows $objRows -PaletteItems (Get-MspkiGuiPaletteIndex -Rows ($g.Rows.ToArray()) -ObjRows $objRows)
            Complete-MspkiGuiObjectsPage -TypeChoice @(Get-MspkiGuiObjectTypeChoice -Rows $objRows)
            Invoke-MspkiGuiPendingOpen -Page Objects
        }
        'Services' {
            # PKI services (one card per service kind; without a graph they are built from the findings alone)
            # @($g.Rows) on the generic list throws "Argument types do not match" in Windows PowerShell 5.1; the pipeline does not.
            $adRead = Test-MspkiGuiAdRead -Data $Data
            $adIssue = Get-MspkiGuiAdReadIssue -Data $Data
            $svc = @(Get-MspkiGuiServiceSection -Index $g.Index -Rows @($g.Rows | Where-Object { $null -ne $_ }) -AdRead $adRead -AdIssue $adIssue)
            Set-MspkiGuiServiceCards -Sections $svc
            Open-MspkiGuiServiceDefault
        }
        'Timeline' {
            # Timeline and chains (GX7): computed by the map worker after the Overview asked for its map (a new results generation starts there).
            Update-MspkiGuiTimelineData -Data $Data
        }
        'Pki' {
            # CAs and templates (GUI-1): the hierarchy, the matrix table and the issued-certificate summary, computed by the worker.
            Update-MspkiGuiPkiData -Data $Data
            # GUI-2 Part B: what each finding offers for its repair, worked out in the background worker (the catalog is read there).
            # D28 (FIX-7 V1-01): scripts only for the check this window ran live; a report opened from a file asks as a saved report.
            try { Request-MspkiGuiMapJob -Kind Fix -Options @{ Findings = $findings; Live = [bool](Test-MspkiGuiLiveShown) } } catch { $null = $_ }
            # MIG-GUI: the servers of the run for "Plan a migration", read in the background worker too, so that the page opens with them.
            # Asked here, after the Overview started this generation of background work (what is asked before that is dropped).
            try { if (-not (Get-MspkiGuiMigrationState).ListReady) { Update-MspkiGuiMigrationPage -Force } } catch { $null = $_ }
        }
    }
    $g.StageMs[$Stage] = [double]$stageSw.Elapsed.TotalMilliseconds
}

function Set-MspkiGuiServiceCards {
    <#
    .SYNOPSIS
    PKI services page, step 1 of 2 (FINISH-1 B4): the cards (Get-MspkiGuiServiceSection, worked out by the background worker after a
    deferred show) and the summary line.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Sections = @())
    $g = $script:MspkiGui; $ui = $g.Ui
    $Data = $g.Data
    $adRead = Test-MspkiGuiAdRead -Data $Data
    $adIssue = Get-MspkiGuiAdReadIssue -Data $Data
    $svc = @($Sections)
    $g.SvcCards = $svc
    Set-MspkiGuiServiceColumn -Force
    $found = 0; $notes = 0
    foreach ($c in $svc) { if ($c.Found) { $found++ }; if ($c.RiskCount -gt 0) { $notes++ } }
    $enrol = 0
    foreach ($row in $g.Rows) { if ($null -ne $row -and [string]$row.Category -eq 'LocalEvidence' -and [string]$row.StatusCode -eq 'ENROLLMENT_FAIL') { $enrol++ } }
    $ui.TxtSvcSummary.Text = Get-MspkiGuiServiceSummaryText -Found $found -Total $svc.Count -WithNotes $notes -EnrollmentProblems $enrol
    # F-08: without Active Directory nothing could have a finding; say why instead of "no service has a finding".
    if (-not $adRead) { $ui.TxtSvcSummary.Text = $(if ($adIssue -eq 'Refused') { 'Services are listed in Active Directory, which refused this account the read (permission denied). Only what this computer holds was checked.' } else { 'Services are listed in Active Directory, which this run could not read. Only what this computer holds was checked.' }) }
    if ($null -eq $g.Index) { $ui.TxtSvcSummary.Text += ' These results have no object graph (older version), so only the findings are shown.' }
    $ui.TxtSvcEmpty.Visibility = 'Collapsed'
}

function Open-MspkiGuiServiceDefault {
    # PKI services page, step 2 of 2 (FINISH-1 B4; GUI-1 review R14): the details pane opens on the service that most needs a look,
    # not on "nothing selected".
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $first = Get-MspkiGuiServiceDefaultTag -Sections @($g.SvcCards)
    if ($first) { try { Open-MspkiGuiServiceItem -Tag $first } catch { $null = $_ } }
}

function Set-MspkiGuiFindingsRows {
    <#
    .SYNOPSIS
    Findings page, step 1 of 3 (FIX-5 B5): the rows (ConvertTo-MspkiGuiRowList, computed by the background worker after a deferred show),
    the fix-script marks, the grid's source, its filter and its sort order.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()]$Rows)
    $g = $script:MspkiGui; $ui = $g.Ui
    $g.Rows = $Rows
    $g.RowById = @{}
    foreach ($r in $g.Rows) { $g.RowById[$r.Id] = $r }
    # GUI-2 B2: the rows that are offered a fix script (for a cause their run confirmed) get the wrench; the chip "Fix script n" shows only them.
    if ($null -eq $g.FixMap) { $g.FixMap = @{} }
    foreach ($fid in @($g.FixMap.Keys)) { if ($g.RowById.ContainsKey($fid)) { Set-MspkiGuiRowFix -Row $g.RowById[$fid] -Count ([int]$g.FixMap[$fid]) } }
    $ui.RunChipFix.Text = [string]$g.FixMap.Count
    $ui.ChipFix.IsChecked = $false
    $ui.ChipFix.Visibility = $(if ($g.FixMap.Count -gt 0) { 'Visible' } else { 'Collapsed' })
    $ui.FindingsGrid.ItemsSource = $g.Rows
    $g.View = [System.Windows.Data.CollectionViewSource]::GetDefaultView($g.Rows)
    # FINISH-1 B4 (AUDIT-6A A6A-34): the predicate is kept and given to the view by Update-MspkiGuiFilter only while a filter is on;
    # the sort order is set in one refresh, not one per line (three passes of a PowerShell predicate held the thread 157 ms).
    $g.FindingsPredicate = [System.Predicate[object]]{
        # LAB-7: the matching rows are worked out once per change of a filter (Update-MspkiGuiFilter); the view asks only whether a row is among them.
        param($row)
        return $script:MspkiGui.RowHit.Contains([string]$row.Id)
    }
    $hold = $g.View.DeferRefresh()
    try {
        $g.View.Filter = $null
        [void]$g.View.SortDescriptions.Add((New-Object System.ComponentModel.SortDescription('StatusRank', [System.ComponentModel.ListSortDirection]::Descending)))
        [void]$g.View.SortDescriptions.Add((New-Object System.ComponentModel.SortDescription('Id', [System.ComponentModel.ListSortDirection]::Ascending)))
    }
    finally { $hold.Dispose() }
}

function Set-MspkiGuiFindingsFilters {
    # Findings page, step 2 of 3 (FIX-5 B5): the filter choices, the status chips and the counts.
    [CmdletBinding()]
    # -Choices (FINISH-1 B4): the three lists' choices when the background worker has worked them out ({ Severity; Category; Confidence }).
    param([AllowNull()]$Choices = $null)
    $g = $script:MspkiGui; $ui = $g.Ui
    foreach ($field in 'Severity', 'Category', 'Confidence') {
        $list = $(if ($null -ne $Choices -and $null -ne $Choices[$field]) { @($Choices[$field]) } else { @(Get-MspkiGuiFilterChoice -Rows $g.Rows -Field $field) })
        $ui['Flt' + $field].ItemsSource = $list
    }
    foreach ($n in @('FltSeverity', 'FltCategory', 'FltConfidence')) { $ui[$n].SelectedIndex = 0 }
    # One pass over the rows for the chips' counts (it was one pipeline per status: nine passes).
    $byStatus = @{}
    foreach ($row in $g.Rows) { $k = [string]$row.StatusKey; if ($byStatus.ContainsKey($k)) { $byStatus[$k]++ } else { $byStatus[$k] = 1 } }
    $chips = New-Object 'System.Collections.Generic.List[object]'
    foreach ($st in (Get-MspkiGuiStatusOrder)) {
        $n = 0; if ($byStatus.ContainsKey([string]$st)) { $n = [int]$byStatus[[string]$st] }
        if ($n -gt 0) { $chips.Add((New-MspkiGuiChip -Status $st -Count $n)) }
    }
    $g.Chips = $chips.ToArray()
    $ui.ChipList.ItemsSource = $g.Chips
    $ui.TxtTabFindings.Text = '{0}' -f $g.Rows.Count
    $ui.TxtCount.Text = '{0} finding{1}' -f $g.Rows.Count, $(if ($g.Rows.Count -eq 1) { '' } else { 's' })
    $ui.CountBlock.Visibility = 'Visible'
}

function Complete-MspkiGuiFindingsPage {
    # Findings page, step 3 of 3 (FIX-5 B5): the filter applied and the first row selected (its details pane filled).
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    Update-MspkiGuiFilter
    if ($g.Rows.Count -gt 0) { $g.Ui.FindingsGrid.SelectedIndex = 0 }
    Invoke-MspkiGuiPendingOpen -Page Findings
}

function Set-MspkiGuiTreeRoot {
    # Discovery map tree (FIX-5 B5): the root built by Get-MspkiDiscoveryTree and ConvertTo-MspkiGuiTreeNode (in the background worker after a
    # deferred show), its count, the pane, and the first item selected.
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Root, [int]$Count = 0)
    $g = $script:MspkiGui; $ui = $g.Ui
    # REL-2D: while the map is on show the tree has no visual parts. Once it had been opened, its rows were made again, hidden, for every
    # results file, and laid out with the map (about 45 ms). They are made when the tree is shown; until the next results file it then keeps
    # its selection and its open branches.
    $ui.MapTree.ItemsSource = $null
    if ($ui.RbMapCanvas.IsChecked) { $ui.MapTree.Template = $null } else { $ui.MapTree.ClearValue([System.Windows.Controls.Control]::TemplateProperty) }
    $ui.MapTree.ItemsSource = @($Root)
    $ui.TxtMapCount.Text = Format-MspkiGuiCount -Count $Count -Singular 'item'
    Show-MspkiGuiNodePane -Node $Root
    $ui.MapTree.UpdateLayout()
    $rc = $ui.MapTree.ItemContainerGenerator.ContainerFromIndex(0)
    if ($null -ne $rc) { $rc.IsSelected = $true }
    if ($ui.RbMapCanvas.IsChecked) { Set-MspkiGuiMapViewMode -Mode Map }
}

function Set-MspkiGuiObjectsData {
    # Objects page, step 1 of 2 (FIX-5 B5): the rows (Get-MspkiGuiObjectList) and the command palette's index (Get-MspkiGuiPaletteIndex),
    # both computed by the background worker after a deferred show; the list's source, filter and grouping.
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$ObjRows = @(), $PaletteItems = $null)
    $g = $script:MspkiGui; $ui = $g.Ui
    $g.ObjRows = @($ObjRows)
    $g.PaletteItems = $PaletteItems
    try { Add-MspkiGuiFixPalette } catch { $null = $_ }
    Add-MspkiGuiPkiPalette
    $ui.ObjList.ItemsSource = $g.ObjRows
    $g.ObjView = [System.Windows.Data.CollectionViewSource]::GetDefaultView($ui.ObjList.ItemsSource)
    # FINISH-1 B4 (AUDIT-6A A6A-34): as on the Findings page: the predicate is on the view only while a filter is on
    # (Update-MspkiGuiObjectFilter), and the grouping is set in one refresh.
    $g.ObjPredicate = [System.Predicate[object]]{
        param($row)
        return $script:MspkiGui.ObjHit.Contains([string]$row.Id)
    }
    if ($null -ne $g.ObjView) {
        $hold = $g.ObjView.DeferRefresh()
        try {
            $g.ObjView.Filter = $null
            $g.ObjView.GroupDescriptions.Clear()
            [void]$g.ObjView.GroupDescriptions.Add((New-Object System.Windows.Data.PropertyGroupDescription('TypeText')))
        }
        finally { $hold.Dispose() }
    }
}

function Complete-MspkiGuiObjectsPage {
    # Objects page, step 2 of 2 (FIX-5 B5): the type filter, the empty note, the filter applied and the first object selected.
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$TypeChoice = @())
    $g = $script:MspkiGui; $ui = $g.Ui
    $ui.FltObjType.ItemsSource = @($TypeChoice)
    $ui.FltObjType.SelectedIndex = 0
    if ($g.ObjRows.Count -eq 0) {
        $ui.TxtObjEmpty.Text = $(if ($null -eq $g.Index) { 'These results were written by an older version of the tool, without the object graph. Run the health check again to see every object.' } else { Get-MspkiGuiNoneText -What 'objects' })
        $ui.TxtObjEmpty.Visibility = 'Visible'
    }
    else { $ui.TxtObjEmpty.Visibility = 'Collapsed' }
    Update-MspkiGuiObjectFilter
    if ($g.ObjRows.Count -gt 0) { $ui.ObjList.SelectedIndex = 0 }
}

function Add-MspkiGuiStageStep {
    <#
    .SYNOPSIS
    FIX-5 B5: queues one small step of putting results on screen on the window's thread (background priority, so input and rendering come
    first). The step is skipped when a newer result was shown since. Its time counts toward its stage: StageMs keeps the longest step.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Stage, [int]$Generation, [Parameter(Mandatory = $true)][scriptblock]$Step, $Argument = $null, [string]$Name = '')
    $g = $script:MspkiGui
    # FINISH-1 B4: a step may carry a name ("Objects/select"), so that a slow step can be told from its stage in StageSteps.
    if ($Name) { $Stage = '{0}/{1}' -f $Stage, $Name }
    $act = [System.Action[string, int, scriptblock, object]]{
        param($stFull, $gn, $sb, $arg)
        $st = ([string]$stFull -split '/', 2)[0]
        $gg = $script:MspkiGui
        if ($null -eq $gg -or $null -eq $gg.Data -or [int]$gg.ShowGeneration -ne $gn) { return }
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        try { & $sb $arg } catch { Add-MspkiGuiLogRow -Row (New-MspkiGuiLogRow -Text ('WARNING Showing the results ({0}) stopped: {1}' -f $st, $_.Exception.Message) -Level 'Warning') }
        $ms = [double]$sw.Elapsed.TotalMilliseconds
        if ($null -eq $gg.StageMs) { $gg.StageMs = @{} }
        if (-not $gg.StageMs.ContainsKey($st) -or $ms -gt [double]$gg.StageMs[$st]) { $gg.StageMs[$st] = $ms }
        if ($null -eq $gg.StageSteps) { $gg.StageSteps = New-Object System.Collections.ArrayList }
        [void]$gg.StageSteps.Add(('{0}:{1}' -f $stFull, $ms.ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture)))
    }
    [void]$g.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, $act, $Stage, $Generation, $Step, $Argument)
}

function Start-MspkiGuiDeferredStage {
    <#
    .SYNOPSIS
    FIX-5 B5 (the 50 ms rule): the pages after a deferred show. The pure work of the Findings rows, the discovery tree and the Objects list
    with the palette index runs in the background worker (Invoke-MspkiGuiStageJob); what it returns is applied in short steps on the window's
    thread (Complete-MspkiGuiStageJob). Then Services, Timeline and Pki follow, one short step each. A newer result drops the rest.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][ValidateSet('Findings', 'Tree', 'Objects', 'Services', 'Rest')][string]$Stage, [int]$Generation)
    $g = $script:MspkiGui
    if ($null -eq $g.Data -or [int]$g.ShowGeneration -ne $Generation) { return }
    if ($Stage -eq 'Rest') {
        foreach ($st in @('Timeline', 'Pki')) {
            Add-MspkiGuiStageStep -Stage $st -Generation $Generation -Argument @($st, $Generation) -Step { param($a) Invoke-MspkiGuiResultStage -Stage $a[0] -Generation $a[1] }
        }
        Add-MspkiGuiStageStep -Stage 'Done' -Generation $Generation -Argument $Generation -Step { param($gn) $script:MspkiGui.ShowDone = $gn; Request-MspkiGuiExplainUpdate }
        return
    }
    $findings = @($g.Data.Findings | Where-Object { $null -ne $_ })
    $opt = @{ Stage = $Stage; ShowGen = $Generation }
    switch ($Stage) {
        'Findings' { $opt.Findings = $findings }
        'Tree' { $opt.Findings = $findings; $opt.Inventory = $g.Data.Inventory; $opt.RunInfo = $g.Data.RunInfo }
        'Objects' { $opt.Index = $g.Index; $opt.RowById = $g.RowById; $opt.Rows = @($g.Rows | Where-Object { $null -ne $_ }) }
        'Services' { $opt.Index = $g.Index; $opt.Rows = $g.Rows.ToArray(); $opt.AdRead = (Test-MspkiGuiAdRead -Data $g.Data); $opt.AdIssue = (Get-MspkiGuiAdReadIssue -Data $g.Data) }
    }
    Request-MspkiGuiMapJob -Kind Stage -Options $opt
}

function Complete-MspkiGuiStageJob {
    # FIX-5 B5: what the background worker computed for one page arrives; it is applied in short steps, then the next page is asked for.
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Result)
    $g = $script:MspkiGui
    $gen = [int]$Result.ShowGen
    if ([string]$Result.Stage -eq 'Overview') {
        # FIX-6 D5: the worker's answer for a deferred show; applied unless a newer show came since (then it is dropped).
        $p = $g.ShowPending
        if ($null -eq $p -or [int]$p.Gen -ne $gen -or [int]$g.ShowGeneration -ne $gen) {
            # FIX-7 (VERIFY-1 V1-06): dropped. When no newer show is waiting either, nothing else will replace the line a run end left.
            if ($null -eq $g.ShowPending -and [string]$g.Ui.TxtStage.Text -eq 'Working out the results...') {
                Set-MspkiGuiState -Text 'Ready. The results on screen were replaced before the earlier ones were shown.' -State Ready
            }
            return
        }
        $g.ShowPending = $null
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        Show-MspkiGuiResult -Data $p.Data -Banner ([string]$p.Banner) -Defer -After $p.After -Prepared $Result -Generation $gen
        $ms = [double]$sw.Elapsed.TotalMilliseconds
        if ($null -eq $g.StageMs) { $g.StageMs = @{} }
        $g.StageMs['Overview'] = $ms
        if ($null -eq $g.StageSteps) { $g.StageSteps = New-Object System.Collections.ArrayList }
        [void]$g.StageSteps.Add(('Overview:{0}' -f $ms.ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture)))
        return
    }
    if ($null -eq $g.Data -or [int]$g.ShowGeneration -ne $gen) { return }
    switch ([string]$Result.Stage) {
        'Findings' {
            Add-MspkiGuiStageStep -Stage 'Findings' -Generation $gen -Name rows -Argument $Result.Rows -Step { param($rows) Set-MspkiGuiFindingsRows -Rows $rows }
            Add-MspkiGuiStageStep -Stage 'Findings' -Generation $gen -Name filters -Argument $Result -Step { param($r) Set-MspkiGuiFindingsFilters -Choices $r.Choices }
            Add-MspkiGuiStageStep -Stage 'Findings' -Generation $gen -Name apply -Step { Update-MspkiGuiFilter }
            Add-MspkiGuiStageStep -Stage 'Findings' -Generation $gen -Name select -Step { if ($script:MspkiGui.Rows.Count -gt 0) { $script:MspkiGui.Ui.FindingsGrid.SelectedIndex = 0 } }
            Add-MspkiGuiStageStep -Stage 'Findings' -Generation $gen -Name chosen -Step { Invoke-MspkiGuiPendingOpen -Page Findings }
            Add-MspkiGuiStageStep -Stage 'Findings' -Generation $gen -Argument $gen -Step { param($gn) Start-MspkiGuiDeferredStage -Stage 'Tree' -Generation $gn }
        }
        'Tree' {
            Add-MspkiGuiStageStep -Stage 'Tree' -Generation $gen -Argument $Result -Step { param($r) Set-MspkiGuiTreeRoot -Root $r.Root -Count ([int]$r.Count) }
            Add-MspkiGuiStageStep -Stage 'Tree' -Generation $gen -Argument $gen -Step { param($gn) Start-MspkiGuiDeferredStage -Stage 'Objects' -Generation $gn }
        }
        'Objects' {
            Add-MspkiGuiStageStep -Stage 'Objects' -Generation $gen -Name data -Argument $Result -Step { param($r) Set-MspkiGuiObjectsData -ObjRows @($r.ObjRows) -PaletteItems $r.PaletteItems }
            Add-MspkiGuiStageStep -Stage 'Objects' -Generation $gen -Name complete -Argument $Result -Step { param($r) Complete-MspkiGuiObjectsPage -TypeChoice @($r.TypeChoice) }
            Add-MspkiGuiStageStep -Stage 'Objects' -Generation $gen -Name chosen -Step { Invoke-MspkiGuiPendingOpen -Page Objects }
            Add-MspkiGuiStageStep -Stage 'Objects' -Generation $gen -Argument $gen -Step { param($gn) Start-MspkiGuiDeferredStage -Stage 'Services' -Generation $gn }
        }
        'Services' {
            # FINISH-1 B4 (AUDIT-6A A6A-34): the cards arrive from the worker; two short steps put them on the page.
            Add-MspkiGuiStageStep -Stage 'Services' -Generation $gen -Name cards -Argument $Result -Step { param($r) Set-MspkiGuiServiceCards -Sections @($r.Sections) }
            Add-MspkiGuiStageStep -Stage 'Services' -Generation $gen -Name open -Step { Open-MspkiGuiServiceDefault }
            Add-MspkiGuiStageStep -Stage 'Services' -Generation $gen -Argument $gen -Step { param($gn) Start-MspkiGuiDeferredStage -Stage 'Rest' -Generation $gn }
        }
    }
}

function Update-MspkiGuiReportButton {
    <#
    .SYNOPSIS
    Enables "Open report" when the run on show has an HTML report (report.html, or <name>-report.html beside <name>-results.json): looked
    for again each time, so a report written later is found when the window comes back to the front. The tooltip says why it is off.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $d = $g.Data
    if ($null -eq $d -or $null -ne $g.Run) { return }
    # D39 (FIX-12, VERIFY-2 V2-01): results opened from a file get a fresh read-only report built from the loaded data; a report.html
    # beside the file is never looked for or opened (it can print fix-script text from another run, account or computer).
    if (-not (Test-MspkiGuiLiveShown)) {
        $busy = ($null -ne $g.ReportJob -and [object]::ReferenceEquals($g.ReportJob, $d))
        $ui.BtnOpenReport.IsEnabled = -not $busy
        $ui.BtnOpenReport.ToolTip = $(if ($busy) { 'Building a read-only report of the results on show...' } else { 'Build a read-only report of the results on show and open it in the browser: it holds no fix script, because these results were opened from a file.' })
        return
    }
    $p = Find-MspkiGuiReportPath -ResultsPath ([string]$d.ResultsPath) -Known ([string]$d.ReportPath)
    if ($p -ne [string]$d.ReportPath) { $d.ReportPath = $p }
    $ui.BtnOpenReport.IsEnabled = [bool]$p
    $ui.BtnOpenReport.ToolTip = $(if ($p) { 'Open {0} in the browser' -f $p } else { 'There is no HTML report next to this results.json (report.html), so there is nothing to open.' })
}

function Open-MspkiGuiReport {
    <#
    .SYNOPSIS
    "Open report" (the button and the palette's "Open the HTML report"). The check run live in this window opens its own report.html.
    Results opened from a file (Open results, History, -OpenResults, even this tool's own earlier save) get a fresh read-only report built
    from the loaded data in the background (owner decision D39): no fix-script text, the read-only line, never the report beside the file.
    A report already built for the same results on show is opened again rather than built twice.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $d = $g.Data
    if ($null -eq $d) { return }
    if (Test-MspkiGuiLiveShown) { Open-MspkiGuiPath -Path ([string]$d.ReportPath) -What 'HTML report'; return }
    $done = $g.ReadOnlyReport
    if ($null -ne $done -and [object]::ReferenceEquals($done.Data, $d) -and (Test-Path -LiteralPath ([string]$done.Path) -PathType Leaf)) { Open-MspkiGuiPath -Path ([string]$done.Path) -What 'read-only report'; return }
    if ($null -ne $g.ReportJob -and [object]::ReferenceEquals($g.ReportJob, $d)) { return }
    $g.ReportJob = $d
    Update-MspkiGuiReportButton
    [void](Show-MspkiGuiToast -Text 'Building a read-only report of these results (no fix scripts, because they were opened from a file)...' -Tone Info)
    Request-MspkiGuiMapJob -Kind Report -Options @{ Data = $d; OutputRoot = [string]$g.OutputRoot }
}

function Complete-MspkiGuiReportJob {
    <#
    .SYNOPSIS
    The read-only report of D39 is ready (or failed): opened only when the results it was built from are still the ones on show and are
    still not a live run; otherwise it is kept for a later click and nothing opens.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Result, [Parameter(Mandatory = $true)][hashtable]$Request)
    $g = $script:MspkiGui
    $src = $(if ($null -ne $Result.PSObject.Properties['Data'] -and $null -ne $Result.Data) { $Result.Data } else { $Request.Options.Data })
    if ($null -ne $g.ReportJob -and [object]::ReferenceEquals($g.ReportJob, $src)) { $g.ReportJob = $null }
    $path = $(if ($null -ne $Result.PSObject.Properties['Path']) { [string]$Result.Path } else { '' })
    $err = [string]$Result.Error
    $current = ($null -ne $g.Data -and [object]::ReferenceEquals($g.Data, $src) -and -not (Test-MspkiGuiLiveShown))
    if ($path -and -not $err) { $g.ReadOnlyReport = @{ Data = $src; Path = $path } }
    Update-MspkiGuiReportButton
    if (-not $current) { return }
    if ($err -or -not $path) {
        $say = 'The read-only report could not be built: {0}' -f $(if ($err) { $err } else { 'the report writer returned no file.' })
        if (-not (Show-MspkiGuiToast -Text $say -Tone Warn)) { Show-MspkiGuiMessage -Text $say -Icon 'Warning' }
        return
    }
    Open-MspkiGuiPath -Path $path -What 'read-only report'
}

function Show-MspkiGuiLogFile {
    <#
    .SYNOPSIS
    Fills the Run Log tab from the run.log of an earlier run (read only).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Path)
    $g = $script:MspkiGui
    $g.LogRows.Clear()
    $g.NoLogForRun = $false
    if (-not $Path -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        # D-19: no fake log line; the page shows a designed empty state instead.
        $g.NoLogForRun = $true
    }
    else {
        foreach ($line in [System.IO.File]::ReadLines($Path)) { Add-MspkiGuiLogRow -Row (ConvertTo-MspkiGuiLogRowFromLine -Line $line) }
    }
    Update-MspkiGuiLogView -Scroll
}

function Get-MspkiGuiOpenErrorText {
    # B-11: what is wrong with a file that could not be opened, in plain words; the technical detail goes to the run log only.
    param([AllowEmptyString()][string]$Message, [bool]$InvalidData = $false)
    $plain = $(if ($InvalidData -or [string]$Message -like 'The file was not found:*' -or [string]$Message -like 'This is not a results.json*' -or [string]$Message -like 'This results file uses format*') { [string]$Message }
            else { 'The results in this file could not be shown. The Run log page has the technical details.' })
    return $plain
}

function Show-MspkiGuiOpenedResults {
    # Shows results that were read from a file (an earlier run): the banner, the pages, the log of that run, the status bar.
    param([Parameter(Mandatory = $true)]$Data, [switch]$Defer)
    $g = $script:MspkiGui
    $when = ConvertTo-MspkiGuiDateTime -Value $(if ($null -ne $Data.RunInfo) { $Data.RunInfo.StartedUtc } else { $null })
    $banner = Get-MspkiGuiEarlierRunNote -When $when -ResultsPath ([string]$Data.ResultsPath) -Notice ([string]$Data.Notice)
    $g.NoteIsLoaded = $true
    Show-MspkiGuiResult -Data $Data -Banner $banner -Defer:$Defer
    Show-MspkiGuiLogFile -Path $Data.LogPath
    $g.Ui.Progress.Value = 0
    $g.Ui.TxtTarget.Text = ''
    # Item 8 of the owner's review: the banner above says it all (with "Run now"); the status bar keeps a short form, with the info icon
    # (loading a file is information, not a warning: the health is on the Overview).
    Set-MspkiGuiState -Text 'Showing an earlier run' -State Loaded
    $g.Ui.Tabs.SelectedItem = $g.Ui.TabSummary
}

function Show-MspkiGuiOpenError {
    # A file that could not be opened: one plain notice, the detail in the run log.
    param([string]$Path, [AllowEmptyString()][string]$Message, [AllowEmptyString()][string]$Inner = '', [bool]$InvalidData = $false)
    $detail = @($Message); if ($Inner) { $detail += $Inner }
    try { Add-MspkiGuiLogRow -Row (New-MspkiGuiLogRow -Text ('WARNING Could not open {0}: {1}' -f $Path, ($detail -join ' | ')) -Level 'Warning') } catch { $null = $_ }
    Show-MspkiGuiMessage -Text (Get-MspkiGuiOpenErrorText -Message $Message -InvalidData $InvalidData) -Title 'Could not open the results' -Icon 'Warning'
}

function Open-MspkiGuiResultsFile {
    <#
    .SYNOPSIS
    Loads an earlier results.json into the window without scanning anything.
    .DESCRIPTION
    -Background (AUDIT-5 A5-13; what the Open dialog, Ctrl+O and the History page use): the file is read and parsed in the window's
    background worker, the Overview is shown when it arrives and the other pages are built one by one after it, so the window keeps
    answering. Without it (start-up with -OpenResults, developer snapshots, tests) everything is done before this returns.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path, [switch]$Background)
    $g = $script:MspkiGui
    if ($Background -and -not $g.MapSync -and $null -ne $g.MapQueue -and (Start-MspkiGuiMapWorker)) {
        $g.OpenSeq = 1 + [int]$g.OpenSeq
        Set-MspkiGuiState -Text ('Opening {0}...' -f (Split-Path -Leaf (Split-Path -Parent ([System.IO.Path]::GetFullPath($Path))))) -State Running
        Request-MspkiGuiMapJob -Kind Open -Options @{ Path = $Path; Seq = [int]$g.OpenSeq }
        return
    }
    try { Show-MspkiGuiOpenedResults -Data (Read-MspkiGuiResults -Path $Path) }
    catch {
        $ex = $_.Exception
        Show-MspkiGuiOpenError -Path $Path -Message ([string]$ex.Message) -Inner $(if ($null -ne $ex.InnerException) { [string]$ex.InnerException.Message } else { '' }) -InvalidData ($ex -is [System.IO.InvalidDataException])
    }
}

function Complete-MspkiGuiOpenJob {
    # The worker read (or could not read) a results file asked for with -Background. An answer for an older request is dropped.
    param([Parameter(Mandatory = $true)]$Result)
    $g = $script:MspkiGui
    if ($null -ne $Result.PSObject.Properties['Seq'] -and [int]$Result.Seq -ne [int]$g.OpenSeq) { return }
    if ([string]$Result.Error) {
        Set-MspkiGuiState -Text 'The file could not be opened.' -State Warn
        Show-MspkiGuiOpenError -Path ([string]$Result.Path) -Message ([string]$Result.Error) -Inner ([string]$Result.Inner) -InvalidData ([bool]$Result.InvalidData)
        return
    }
    try { Show-MspkiGuiOpenedResults -Data $Result.Data -Defer }
    catch { Show-MspkiGuiOpenError -Path ([string]$Result.Path) -Message ([string]$_.Exception.Message) }
}

function Start-MspkiGuiRunspace {
    <#
    .SYNOPSIS
    Starts the engine in a background runspace so that the window never freezes. Returns the handle object.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$ModulePath,
        [Parameter(Mandatory = $true)][hashtable]$Parameters,
        [Parameter(Mandatory = $true)]$Control
    )
    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create()
    $ps.Runspace = $rs
    $script = {
        param($modulePath, $runParameters, $control)
        Import-Module -Name $modulePath -Force -ErrorAction Stop
        Start-MspkiHealthCheck @runParameters -Control $control
    }
    [void]$ps.AddScript($script.ToString(), $true)
    [void]$ps.AddArgument($ModulePath)
    [void]$ps.AddArgument($Parameters)
    [void]$ps.AddArgument($Control)
    $handle = $ps.BeginInvoke()
    return [pscustomobject]@{ PowerShell = $ps; Runspace = $rs; Handle = $handle; Control = $Control; Started = [DateTime]::Now; CancelRequested = $null }
}

function Stop-MspkiGuiRunspace {
    <#
    .SYNOPSIS
    Ends a background run for good (used when the window closes and the engine does not stop in time).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Run)
    if ($null -eq $Run) { return }
    try { [void]$Run.PowerShell.BeginStop($null, $null) } catch { }
}

function Request-MspkiGuiOpenAfterRun {
    <#
    .SYNOPSIS
    B-18 (test round 0): Ctrl+O while a run is still going (or still saving its partial results after a cancel) is never ignored without a
    word: the window says why and opens the file dialog as soon as the run has finished.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g.Run) { return }
    $g.OpenAfterRun = $true
    $why = $(if ($null -ne $g.Run.CancelRequested) { 'The cancelled run is still saving its partial results.' } else { 'A run is in progress.' })
    [void](Show-MspkiGuiToast -Title 'Open results' -Text ('{0} The file dialog opens as soon as it has finished.' -f $why) -Tone Info)
}

function Request-MspkiGuiCancel {
    <#
    .SYNOPSIS
    Asks the running engine to stop at the next stage or probe (partial results are still written).
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g.Run) { return }
    $g.Run.Control['Cancel'] = $true
    if ($null -eq $g.Run.CancelRequested) { $g.Run.CancelRequested = [DateTime]::Now }
    $g.Ui.BtnCancel.IsEnabled = $false
    Set-MspkiGuiState -Text 'Cancelling... waiting for the current step to finish (a few seconds at most).' -State Warn
    # GUI-10: the hero says it too, at once (the next timer tick keeps it).
    try { Update-MspkiGuiRunningHero } catch { $null = $_ }
}

function Update-MspkiGuiWaitingPage {
    <#
    .SYNOPSIS
    GUI-10: what every page says while it has no results: before a run, what to do; while a run is going on, that it is going on (one
    voice, Get-MspkiGuiWaitText). Called when the results are cleared and when a run starts or ends; does nothing while results are on show.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g -or $null -ne $g.Data) { return }
    $ui = $g.Ui
    $run = ($null -ne $g.Run)
    # Results of a finished run are being put on the pages: each page says so until its own are there. Only words are set here (this
    # runs inside the first step of a show, which must stay short); the pages' own reset has already emptied them.
    $arr = ((-not $run) -and [bool]$g.WaitArriving)
    $ui.TxtGridEmpty.Text = Get-MspkiGuiWaitText -What 'the findings' -Running $run -Arriving $arr
    $ui.TxtObjEmpty.Text = Get-MspkiGuiWaitText -What 'the objects of your PKI' -Running $run -Arriving $arr
    $ui.TxtSvcEmpty.Text = Get-MspkiGuiWaitText -What 'the PKI services' -Running $run -Arriving $arr
    $ui.TxtPkiEmpty.Text = Get-MspkiGuiWaitText -What 'the CAs and their templates' -Running $run -Arriving $arr
    $ui.BtnPkiRun.Visibility = $(if ($run -or $arr) { 'Collapsed' } else { 'Visible' })
    $ui.TxtPkiAddrEmptyTitle.Text = $(if ($arr) { 'The results are arriving' } elseif ($run) { 'The run is in progress' } else { 'No results yet' })
    $ui.TxtPkiAddrEmptyText.Text = $(if ($arr) { 'This view shows every address of the run in a moment.' } elseif ($run) { 'This view shows every address of the run when it finishes; the Overview shows the run live.' } else { 'Run the health check, or open an earlier run, to see every address the run found.' })
    if ($arr) {
        $ui.TxtTlEmpty.Text = Get-MspkiGuiWaitText -What 'the certificates and CRLs over time' -Arriving $true
        $ui.TxtMapPageEmpty.Text = Get-MspkiGuiWaitText -What 'the map' -Arriving $true
        $ui.TxtQrEmptyTitle.Text = 'The results are arriving'; $ui.TxtQrEmptyText.Text = 'This page shows how ready this PKI is for post-quantum cryptography in a moment.'
        $ui.TxtMgEmptyTitle.Text = 'The results are arriving'; $ui.TxtMgEmptyText.Text = 'This page lists the servers of the run in a moment. It plans and never acts.'
        $ui.BtnMgEmptyRun.Visibility = 'Collapsed'
        return
    }
    try { Show-MspkiGuiTimelineEmpty -Text (Get-MspkiGuiWaitText -What 'the certificates and CRLs over time' -Running $run); $ui.TxtTlAsOf.Text = $(if ($run) { 'The run is in progress' } else { 'No results yet' }) } catch { $null = $_ }
    if ($null -ne $g.MapQueue) { try { Show-MspkiGuiMapPageEmpty } catch { $null = $_ } }
    try {
        $empty = Get-MspkiGuiQuantumView -Data $null -Running:$run
        $ui.TxtQrEmptyTitle.Text = [string]$empty.EmptyTitle; $ui.TxtQrEmptyText.Text = [string]$empty.EmptyText
    } catch { $null = $_ }
    try { Show-MspkiGuiMigrationEmpty } catch { $null = $_ }
}

function Start-MspkiGuiRun {
    <#
    .SYNOPSIS
    Reads the options, clears the window and starts a new health check in the background.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -ne $g.Run) { return }
    $timeout = Test-MspkiGuiTimeout -Text ([string]$ui.TxtTimeout.Text)
    if ($null -eq $timeout) {
        $ui.ExpOptions.IsExpanded = $true
        Show-MspkiGuiMessage -Text 'The timeout must be a whole number of seconds from 1 to 120.' -Title 'Check the options' -Icon 'Warning'
        $ui.TxtTimeout.Focus() | Out-Null
        return
    }
    $params = @{
        OutputPath            = $g.OutputRoot
        TimeoutSeconds        = $timeout
        SkipNetwork           = [bool]$ui.ChkSkipNetwork.IsChecked
        UseSystemProxy        = [bool]$ui.ChkProxy.IsChecked
        IncludeNdesAdminProbe = [bool]$ui.ChkNdesAdmin.IsChecked
        # GUI-1 (REQUIREMENTS IC-01): the opt-in read of what each CA issued. Off unless the user turned the switch on.
        IncludeIssuedCertificates = [bool]$ui.ChkIssued.IsChecked
    }
    # GUI-7 Priority 3a and 3f: the user's watch-list and the thresholds of this window go to the run as its own optional parameters
    # (-WatchAddress and the threshold parameters); nothing is passed when the list is empty or a value is the default.
    try { foreach ($k in @((Get-MspkiGuiRunExtra).Keys)) { $params[$k] = (Get-MspkiGuiRunExtra)[$k] } } catch { $null = $_ }
    Clear-MspkiGuiResult
    # D28: the earlier live run is no longer the one on show once a new run starts.
    $g.LiveData = $null
    $g.LogRows.Clear()
    $g.NoLogForRun = $false
    Update-MspkiGuiLogView
    $g.FinishedStages = New-Object 'System.Collections.Generic.List[string]'
    $ui.Progress.Value = 0
    Set-MspkiGuiState -Text 'Starting...' -State Running
    $ui.TxtTarget.Text = ''
    $ui.TxtElapsed.Text = 'Elapsed 0:00'
    $ui.TxtWelcomeContext.Text = 'A run is in progress. Findings appear here when it finishes; the Run log page shows the run live.'
    $ui.Tabs.SelectedItem = $ui.TabSummary
    $control = New-MspkiRunControl
    try {
        $g.Run = Start-MspkiGuiRunspace -ModulePath $g.ModulePath -Parameters $params -Control $control
    }
    catch {
        $g.Run = $null
        Show-MspkiGuiMessage -Text ('The run could not be started: {0}' -f $_.Exception.Message) -Title 'MSPKI Health Check' -Icon 'Error'
        return
    }
    Set-MspkiGuiBusy -Busy $true
    Update-MspkiGuiWaitingPage
    $ui.Progress.Visibility = 'Visible'
    $g.Timer.Start()
}

function Receive-MspkiGuiProgress {
    <#
    .SYNOPSIS
    Timer tick: reads the engine's progress queue, updates the window, and finishes the run when the engine is done.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $run = $g.Run
    if ($null -eq $run) { $g.Timer.Stop(); return }
    $ui = $g.Ui
    $q = $run.Control['Queue']
    $item = $null
    $n = 0
    $added = $false
    while ($n -lt 400 -and $q.TryDequeue([ref]$item)) {
        $n++
        switch ($item.Kind) {
            'StageStart' {
                $g.CurrentStage = [string]$item.Text
                if ($item.Text -ne 'Discovery' -and $null -eq $run.CancelRequested) { Set-MspkiGuiState -Text ('Running: {0}' -f (Get-MspkiGuiStageLabel -Stage ([string]$item.Text))) -State Running }
            }
            'StageEnd' {
                if (-not $g.FinishedStages.Contains([string]$item.Text)) { $g.FinishedStages.Add([string]$item.Text) }
                $ui.Progress.Value = Get-MspkiGuiProgressPercent -FinishedStages $g.FinishedStages.ToArray()
            }
            'Target' { $ui.TxtTarget.Text = [string]$item.Text }
            'Log' { Add-MspkiGuiLogRow -Row (ConvertTo-MspkiGuiLogRow -Message $item); $added = $true }
            { $_ -in @('Entity', 'Relation', 'Probe') } { if ($null -ne $g.Live) { [void](Add-MspkiGuiLiveItem -State $g.Live -Item $item) } }
        }
    }
    if ($null -ne $g.Live) {
        Update-MspkiGuiRunningHero
        # The map is redrawn at most twice a second, and only when something changed.
        if ($g.Live.Version -ne $g.Live.DrawnVersion -and ([DateTime]::Now - $g.Live.LastDraw).TotalMilliseconds -ge 500) { Update-MspkiGuiLiveMap }
    }
    if ($added) { Update-MspkiGuiLogView -Scroll }
    $el = [DateTime]::Now - $run.Started
    $ui.TxtElapsed.Text = 'Elapsed {0}' -f (Get-MspkiGuiDurationText -Seconds $el.TotalSeconds)

    # The window was closed during the run: wait a little for the engine to stop, then end it.
    if ($g.CloseRequested -and $null -ne $run.CancelRequested -and ([DateTime]::Now - $run.CancelRequested).TotalSeconds -gt 45 -and -not $run.Handle.IsCompleted) {
        Stop-MspkiGuiRunspace -Run $run
        $g.Run = $null
        $g.Timer.Stop()
        $g.Window.Close()
        return
    }
    if ($run.Handle.IsCompleted -and $q.IsEmpty) { Complete-MspkiGuiRun }
}

function Complete-MspkiGuiRun {
    <#
    .SYNOPSIS
    Collects the finished run, shows its results and returns the window to the idle state.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $run = $g.Run
    $g.Timer.Stop()
    # A map that was built live is not built a second time when the results arrive (only its health colours settle).
    $g.LiveWasShown = ($null -ne $g.Live -and $g.Live.Shown.Count -gt 0)
    $result = $null
    $problem = ''
    try {
        $out = @($run.PowerShell.EndInvoke($run.Handle))
        if ($out.Count -gt 0) { $result = $out[$out.Count - 1] }
    }
    catch { $problem = $_.Exception.Message }
    foreach ($e in @($run.PowerShell.Streams.Error)) {
        Add-MspkiGuiLogRow -Row (New-MspkiGuiLogRow -Text ('ERROR {0}' -f $e.ToString()) -Level 'Error')
        if (-not $problem) { $problem = $e.ToString() }
    }
    $cancelled = ($null -ne $run.CancelRequested)
    try { $run.PowerShell.Dispose(); $run.Runspace.Dispose() } catch { }
    $g.Run = $null
    $g.CurrentStage = ''
    Set-MspkiGuiBusy -Busy $false
    $ui.Progress.Visibility = 'Hidden'
    $ui.TxtTarget.Text = ''
    if ($null -ne $result -and $null -ne $result.Findings) {
        # FIX-6 D5: the Overview is worked out by the background worker; the status line and the toast follow once it is on screen.
        Set-MspkiGuiState -Text 'Working out the results...' -State Running
        Show-MspkiGuiRunResult -Result $result -Cancelled ([bool]$cancelled) -Defer
        Update-MspkiGuiLogView -Scroll
    }
    else {
        Clear-MspkiGuiResult
        Set-MspkiGuiState -Text 'The run ended without results. See the Run log page.' -State Bad
        Show-MspkiGuiRunError -Problem ([string]$problem) -Cancelled ([bool]$cancelled)
        if ($problem -and -not $g.CloseRequested) { [void](Show-MspkiGuiToast -Title 'The run stopped with an error' -Text 'The Overview says what it means and what to try.' -Tone Bad) }
    }
    if ($g.CloseRequested) { $g.Window.Close(); return }
    # B-18: an Open results asked for during the run opens now.
    if ($g.OpenAfterRun) { $g.OpenAfterRun = $false; [void]$g.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action]{ Invoke-MspkiGuiOpenDialog }) }
}

function Show-MspkiGuiRunResult {
    <#
    .SYNOPSIS
    Shows the result of the check this window just ran (the engine's own objects, handed back in memory by the run's runspace) and
    marks it as the live run: the only results for which fix scripts are offered (owner decision D28, FIX-7 V1-01). Called only when a
    run of this window finishes (Complete-MspkiGuiRun). Without -Defer everything is built before this returns (tests).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Result, [bool]$Cancelled = $false, [switch]$Defer)
    $g = $script:MspkiGui
    $log = ''
    if ($Result.OutputFolder) { $log = Join-Path $Result.OutputFolder 'run.log' }
    # The object graph is read back from results.json, so a live run and an opened file show exactly the same objects.
    $graph = $null
    if ($Result.ResultsPath -and (Test-Path -LiteralPath ([string]$Result.ResultsPath) -PathType Leaf)) {
        try { $graph = (Read-MspkiGuiResults -Path ([string]$Result.ResultsPath)).Graph }
        catch { Add-MspkiGuiLogRow -Row (New-MspkiGuiLogRow -Text ('WARNING The object graph could not be read back from results.json: {0}' -f $_.Exception.Message) -Level 'Warning') }
    }
    $data = [pscustomobject][ordered]@{
        RunInfo = $Result.RunInfo; Inventory = $Result.Inventory; Findings = @($Result.Findings); ExitCode = $Result.ExitCode; Graph = $graph
        OutputFolder = [string]$Result.OutputFolder; ResultsPath = [string]$Result.ResultsPath; ReportPath = [string]$Result.ReportPath; LogPath = $log
        Coverage = (Get-MspkiRunCoverage -Findings @($Result.Findings) -RunInfo $Result.RunInfo -Inventory $Result.Inventory)
    }
    $g.LastFolder = [string]$Result.OutputFolder
    # D28: this object, and only this object, is the live run (Test-MspkiGuiLiveShown compares by reference).
    $g.LiveData = $data
    if ($Defer) { Show-MspkiGuiResult -Data $data -Defer -After @{ Cancelled = [bool]$Cancelled; RunKey = [string]$Result.OutputFolder } }
    else { Show-MspkiGuiResult -Data $data }
}

function Complete-MspkiGuiRunShown {
    <#
    .SYNOPSIS
    FIX-6 D5: the end of a live run once its Overview is on screen: the status line, the toast, the celebration of a healthy run, and the
    Overview selected. (These read the summary, which the background worker works out.)
    #>
    [CmdletBinding()]
    param([bool]$Cancelled = $false, [string]$RunKey = '')
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.Summary) { return }
    $state = 'Done'
    if ($g.Summary.Health.Level -ne 'Green') { $state = 'Warn' }
    if ($Cancelled) {
        Set-MspkiGuiState -Text 'Cancelled. Partial results are shown and were saved.' -State Warn
        if (-not $g.CloseRequested) { [void](Show-MspkiGuiHeadNote -Kind Run -Title 'Run cancelled' -Text 'What was found so far is shown and was saved.' -Tone Warn) }
    }
    else {
        $ui.Progress.Value = 100; Set-MspkiGuiState -Text ('Finished: {0}' -f $g.Summary.Health.Title) -State $state
        $tone = 'Good'; if ($state -ne 'Done') { $tone = 'Info' }
        if (-not $g.CloseRequested) { [void](Show-MspkiGuiHeadNote -Kind Run -Title 'Run finished' -Text ([string]$g.Summary.Health.Title) -Tone $tone) }
        # GX9: once per healthy live run, a short celebration (the toast says what it does and does not mean).
        if (-not $g.CloseRequested) { try { [void](Invoke-MspkiGuiCelebration -RunKey $RunKey) } catch { $null = $_ } }
    }
    if (-not $g.CloseRequested) { $ui.Tabs.SelectedItem = $ui.TabSummary }
}

function Show-MspkiGuiRunError {
    <#
    .SYNOPSIS
    The welcome card's error state after a run that ended without results (D-08): what happened, what it means, the likely causes
    with a read-only check each, and buttons (Open run log, Run again, Change options).
    #>
    [CmdletBinding()]
    param([string]$Problem = '', [bool]$Cancelled = $false)
    $ui = $script:MspkiGui.Ui
    $problem = $Problem; $cancelled = $Cancelled
    $why = 'See the Run log page for the reason, then try again.'
    if ($problem) { $why = '{0} See the Run log page for details, then try again.' -f $problem }
    if ($cancelled) { $why = 'The run was cancelled before it produced results. Start it again when you are ready.' }
    $ui.TxtWelcomeError.Text = $why
    $tsec = 0; [void][int]::TryParse([string]$ui.TxtTimeout.Text, [ref]$tsec)
    # F-25: the checks name this computer's own domain (known from the Windows session) instead of a placeholder.
    # Audit 4 M-2: through the session-identity helper, so a developer snapshot shows the demo domain, never this computer's.
    $ev = Get-MspkiGuiRunErrorView -Problem $(if ($cancelled) { '' } else { [string]$problem }) -TimeoutSeconds $tsec -Domain (Get-MspkiGuiSessionIdentity).DnsDomain
    $ui.TxtWelcomeErrorMeaning.Text = $(if ($cancelled) { '' } else { $ev.Meaning })
    $ui.TxtWelcomeErrorMeaning.Visibility = $(if ($cancelled) { 'Collapsed' } else { 'Visible' })
    $ui.WelcomeErrorCauses.ItemsSource = $(if ($cancelled) { @() } else { @($ev.Causes) })
    $ui.TxtWelcomeErrorCausesLabel.Visibility = $(if (-not $cancelled -and $ev.HasCauses) { 'Visible' } else { 'Collapsed' })
    $ui.WelcomeError.Visibility = 'Visible'; $ui.WelcomeSteps.Visibility = 'Collapsed'
}

function Open-MspkiGuiPath {
    <#
    .SYNOPSIS
    Hands one existing file or folder to the Windows shell (the report in the browser, the folder in Explorer).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Path, [string]$What = 'item')
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) {
        Show-MspkiGuiMessage -Text ('The {0} does not exist yet.' -f $What) -Icon 'Information'
        return
    }
    Assert-MspkiGuiNoTestDialog -What ('the {0} handed to the shell: {1}' -f $What, $Path)
    try { Invoke-Item -LiteralPath $Path -ErrorAction Stop }
    catch { Show-MspkiGuiMessage -Text ('Could not open the {0}: {1}' -f $What, $_.Exception.Message) -Icon 'Warning' }
}

function Move-MspkiGuiPaneToCauses {
    <#
    .SYNOPSIS
    Scrolls a details pane so that its first probable cause is at the top (D-18). Finds the causes list by its Tag in the pane's visual tree.
    #>
    [CmdletBinding()]
    param([string]$HostName = 'FindingHost')
    $hostCtl = $script:MspkiGui.Ui[$HostName]
    if ($null -eq $hostCtl) { return }
    $hostCtl.UpdateLayout()
    $stack = New-Object System.Collections.Stack
    $stack.Push($hostCtl)
    $target = $null
    while ($stack.Count -gt 0 -and $null -eq $target) {
        $n = $stack.Pop()
        if ($n -is [System.Windows.FrameworkElement] -and [string]$n.Tag -eq 'CausesList') { $target = $n; break }
        $count = 0
        try { $count = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($n) } catch { $count = 0 }
        for ($i = 0; $i -lt $count; $i++) { $stack.Push([System.Windows.Media.VisualTreeHelper]::GetChild($n, $i)) }
    }
    if ($null -eq $target) { return }
    $sv = [System.Windows.Media.VisualTreeHelper]::GetParent($target)
    while ($null -ne $sv -and $sv -isnot [System.Windows.Controls.ScrollViewer]) { $sv = [System.Windows.Media.VisualTreeHelper]::GetParent($sv) }
    if ($null -eq $sv) { return }
    $top = $target.TransformToAncestor($sv).Transform((New-Object System.Windows.Point(0, 0))).Y
    # GUI-10: the target is the block that begins with the answer card (its own top margin is the space above it).
    $sv.ScrollToVerticalOffset([math]::Max(0, $sv.VerticalOffset + $top))
}

function Add-MspkiGuiPendingOpen {
    <#
    .SYNOPSIS
    Keeps a choice made on the Overview for a page that is still being built after a run (C5-24): the page opens at once and says so, and
    the choice is carried out when the page is ready (Invoke-MspkiGuiPendingOpen). The last choice counts. False when the page is ready.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][ValidateSet('Findings', 'Objects')][string]$Page, [Parameter(Mandatory = $true)][string]$Kind, [string]$Value = '', [switch]$ToCauses)
    $g = $script:MspkiGui
    if ($null -eq $g.Data -or [int]$g[$Page + 'Ready'] -eq [int]$g.ShowGeneration) { return $false }
    $g.PendingOpen = @{ Page = $Page; Kind = $Kind; Value = $Value; ToCauses = [bool]$ToCauses; Gen = [int]$g.ShowGeneration }
    $say = 'One moment: this page is being built. What you chose opens by itself.'
    if ($Page -eq 'Findings') { $g.Ui.TxtShowing.Text = $say; $g.Ui.Tabs.SelectedItem = $g.Ui.TabFindings } else { $g.Ui.ObjHost.Content = Get-MspkiGuiEmptyPane -Text $say; $g.Ui.Tabs.SelectedItem = $g.Ui.TabObjects }
    return $true
}

function Invoke-MspkiGuiPendingOpen {
    # C5-24: a page is ready. Carries out what was chosen for it meanwhile, unless the user has gone to another page since.
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][ValidateSet('Findings', 'Objects')][string]$Page)
    $g = $script:MspkiGui
    $g[$Page + 'Ready'] = [int]$g.ShowGeneration
    $p = $g.PendingOpen
    if ($null -eq $p -or $p.Page -ne $Page) { return }
    $g.PendingOpen = $null
    if ([int]$p.Gen -ne [int]$g.ShowGeneration -or -not [object]::ReferenceEquals($g.Ui.Tabs.SelectedItem, $g.Ui['Tab' + $Page])) { return }
    switch ($p.Kind) {
        'Finding' { Show-MspkiGuiFinding -Id $p.Value -ToCauses:($p.ToCauses) }
        'Area' { Show-MspkiGuiArea -Tag $p.Value }
        'AllActions' { Show-MspkiGuiAllActions }
        'Status' { Show-MspkiGuiFilteredStatus -Value $p.Value }
        'Object' { Show-MspkiGuiObject -Id $p.Value }
        'ObjectType' { Show-MspkiGuiObjectsOfType -Type $p.Value }
    }
}

function Show-MspkiGuiFinding {
    <#
    .SYNOPSIS
    Opens one finding in the Findings tab (clears the filters first so that the row is visible) and selects it.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Id, [switch]$ToCauses)
    $g = $script:MspkiGui
    $ui = $g.Ui
    # C5-24: right after a run the actions are on screen before the list of findings is built. The choice is kept and opened when it is.
    if (Add-MspkiGuiPendingOpen -Page Findings -Kind Finding -Value $Id -ToCauses:$ToCauses) { return }
    if (-not $g.RowById.ContainsKey($Id)) { [void](Show-MspkiGuiToast -Text 'This finding is not in the results on show.' -Tone Info); return }
    $row = $g.RowById[$Id]
    $ui.Tabs.SelectedItem = $ui.TabFindings
    $visible = Test-MspkiGuiRowFilter -Row $row -Text $g.Filter.Text -Status $g.Filter.Status -Category $g.Filter.Category -Confidence $g.Filter.Confidence -Severity $g.Filter.Severity -FixOnly ([bool]$g.Filter.FixOnly)
    if (-not $visible) { Clear-MspkiGuiFilter }
    $ui.FindingsGrid.SelectedItem = $row
    $ui.FindingsGrid.ScrollIntoView($row)
    $ui.FindingsGrid.Focus() | Out-Null
    # D-18: opened from "What to do next", the pane starts at the first cause (its first check is a click away, no scroll).
    if ($ToCauses) { [void]$ui.FindingHost.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, [System.Action]{ Move-MspkiGuiPaneToCauses -HostName 'FindingHost' }) }
}

function Show-MspkiGuiFilteredStatus {
    <#
    .SYNOPSIS
    From a Summary tile: opens the Findings tab filtered to one status or one severity.
    #>
    [CmdletBinding()]
    param([string]$Value)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if (-not $Value) { return }
    if ((Add-MspkiGuiPendingOpen -Page Findings -Kind Status -Value $Value) -or $null -eq $g.View) { return }
    Clear-MspkiGuiFilter
    if ($script:MspkiGuiStatusOrder -contains $Value) {
        foreach ($c in $g.Chips) { if ([string]$c.Tag -eq $Value) { $c.IsChecked = $true } }
    }
    else {
        $idx = @($ui.FltSeverity.Items).IndexOf($Value)
        if ($idx -ge 0) { $ui.FltSeverity.SelectedIndex = $idx }
    }
    Update-MspkiGuiFilter
    $ui.Tabs.SelectedItem = $ui.TabFindings
}

function Get-MspkiGuiSelectedRowsText {
    <#
    .SYNOPSIS
    The selected rows of the Findings grid as tab-separated text (what "Copy selected rows" puts on the clipboard).
    #>
    [CmdletBinding()]
    param()
    $grid = $script:MspkiGui.Ui.FindingsGrid
    $lines = foreach ($r in @($grid.SelectedItems)) {
        (@($r.Id, $r.Status, $r.Severity, $r.Category, $r.Target, $r.Endpoint, $r.Confidence, $r.Message) | ForEach-Object { ([string]$_) -replace '[\t\r\n]+', ' ' }) -join "`t"
    }
    return ($lines -join "`r`n")
}

function Export-MspkiGuiFilteredView {
    <#
    .SYNOPSIS
    Writes the findings that match the current filters to a CSV file in the run's output folder (never anywhere else).
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.View -or $g.Rows.Count -eq 0) { Show-MspkiGuiMessage -Text 'There are no findings to export yet.' -Icon 'Information'; return }
    $items = @($g.View | ForEach-Object { $_.Finding })
    if ($items.Count -eq 0) { Show-MspkiGuiMessage -Text ((Get-MspkiGuiNoMatchText -What 'finding').TrimEnd('.') + ', so there is nothing to export.') -Icon 'Information'; return }
    $folder = ''
    if ($null -ne $g.Data -and $g.Data.OutputFolder) { $folder = [string]$g.Data.OutputFolder }
    $rootFull = [System.IO.Path]::GetFullPath($g.OutputRoot).TrimEnd('\') + '\'
    if (-not $folder -or -not ([System.IO.Path]::GetFullPath($folder).TrimEnd('\') + '\').StartsWith($rootFull, [System.StringComparison]::OrdinalIgnoreCase)) { $folder = $g.OutputRoot }
    $path = Join-Path $folder ('findings-filtered-{0}.csv' -f [DateTime]::Now.ToString('yyyyMMdd-HHmmss'))
    try {
        $mod = Get-Module -Name MspkiHealthCheck
        & $mod {
            param($p, $f, $v)
            $text = ConvertTo-MspkiCsvText -Findings $f
            [void](Use-MspkiOutputFolder -Path (Split-Path -Parent $p))
            Write-MspkiOutputFile -Path $p -Content (Add-MspkiCsvToolVersion -Csv $text -ToolVersion $v) -Bom
        } $path $items $(if ($null -ne $g.Data -and $null -ne $g.Data.RunInfo) { [string]$g.Data.RunInfo.ToolVersion } else { '' })
        $g.LastExport = $path
        Set-MspkiGuiState -Text ('Exported {0} to {1}' -f (Format-MspkiGuiCount -Count $items.Count -Singular 'finding'), (Split-Path -Leaf $path)) -State Done
        if (-not (Show-MspkiGuiToast -Title 'Export finished' -Text ('{0} written to {1}' -f (Format-MspkiGuiCount -Count $items.Count -Singular 'finding'), $path) -Tone Good)) {
            Show-MspkiGuiMessage -Text ('Exported {0} to:{1}{2}' -f (Format-MspkiGuiCount -Count $items.Count -Singular 'finding'), [Environment]::NewLine, $path) -Title 'Export finished'
        }
    }
    catch { Show-MspkiGuiMessage -Text ('The export failed: {0}' -f $_.Exception.Message) -Title 'Export' -Icon 'Warning' }
}

function Set-MspkiGuiTreeExpansion {
    <#
    .SYNOPSIS
    Expands or collapses every branch of the Discovery Map tree (the first level stays open when collapsing).
    #>
    [CmdletBinding()]
    param($Parent, [bool]$Expand, [int]$Depth = 0)
    foreach ($item in @($Parent.Items)) {
        $c = $Parent.ItemContainerGenerator.ContainerFromItem($item)
        if ($null -eq $c) { continue }
        if ($Expand) { $c.IsExpanded = $true } else { $c.IsExpanded = ($Depth -lt 1) }
        if ($c.IsExpanded) { $c.UpdateLayout() }
        Set-MspkiGuiTreeExpansion -Parent $c -Expand $Expand -Depth ($Depth + 1)
    }
}

function Invoke-MspkiGuiOpenDialog {
    <#
    .SYNOPSIS
    Asks for an earlier results.json and shows it (nothing is scanned).
    #>
    [CmdletBinding()]
    param()
    Assert-MspkiGuiNoTestDialog -What 'the open-file dialog (Open an earlier results.json)'
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title = 'Open an earlier results.json'
    $dlg.Filter = 'results.json|results.json|JSON files (*.json)|*.json'
    $root = $script:MspkiGui.OutputRoot
    if (Test-Path -LiteralPath $root -PathType Container) { $dlg.InitialDirectory = $root }
    if ($dlg.ShowDialog($script:MspkiGui.Window)) { Open-MspkiGuiResultsFile -Path $dlg.FileName -Background }
}

function Select-MspkiGuiTab {
    [CmdletBinding()]
    param([int]$Index)
    $ui = $script:MspkiGui.Ui
    # Page indexes are fixed (palette actions and tests use them); "CAs and templates" (GUI-1) is 9 although the navigation shows it third,
    # "Quantum Readiness" (GUI-8) is 10 and "Plan a migration" (MIG-GUI) is 11 although both stand before Learn.
    $tabs = @($ui.TabSummary, $ui.TabFindings, $ui.TabMap, $ui.TabTimeline, $ui.TabObjects, $ui.TabServices, $ui.TabHistory, $ui.TabLog, $ui.TabLearn, $ui.TabPki, $ui.TabQuantum, $ui.TabMigration)
    if ($Index -ge 0 -and $Index -lt $tabs.Count) { $ui.Tabs.SelectedItem = $tabs[$Index] }
}

# ===== Toasts, command palette and keyboard paths (GX4) =====

function Show-MspkiGuiToast {
    <#
    .SYNOPSIS
    Shows a short in-app notice at the lower left of the page, above a table's footer (GUI-7 W-27), in place of a Windows message box. It closes by itself (Info and
    Good after 5 s, Warn after 8 s, Bad after 12 s; the timer pauses while the mouse is over it) or with its X. At most three are shown.
    Returns $false when the window is not there yet (the caller then falls back to a message box).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Text, [string]$Title = '', [ValidateSet('Info', 'Good', 'Warn', 'Bad')][string]$Tone = 'Info', [int]$Seconds = 0, [string]$ActionText = '', [scriptblock]$Action = $null)
    $g = $script:MspkiGui
    if ($null -eq $g -or $null -eq $g.Ui -or -not $g.Ui.ContainsKey('ToastHost') -or -not $g.Window.IsVisible) { return $false }
    $toastHost = $g.Ui.ToastHost
    if ($Seconds -le 0) { $Seconds = @{ Info = 5; Good = 5; Warn = 8; Bad = 12 }[$Tone] }
    $fore = @{ Info = 'B.InfoFore'; Good = 'B.GoodFore'; Warn = 'B.WarnFore'; Bad = 'B.BadFore' }[$Tone]
    $glyph = @{ Info = 0xE946; Good = 0xE73E; Warn = 0xE7BA; Bad = 0xE711 }[$Tone]
    $card = New-Object System.Windows.Controls.Border
    $card.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'B.Card')
    $card.SetResourceReference([System.Windows.Controls.Border]::BorderBrushProperty, 'B.Border')
    $card.BorderThickness = New-Object System.Windows.Thickness(1)
    $card.CornerRadius = New-Object System.Windows.CornerRadius(8)
    $card.Margin = New-Object System.Windows.Thickness(0, 8, 0, 0)
    $shadow = New-Object System.Windows.Media.Effects.DropShadowEffect
    $shadow.BlurRadius = 18; $shadow.ShadowDepth = 3; $shadow.Opacity = 0.18
    $card.Effect = $shadow
    $dock = New-Object System.Windows.Controls.DockPanel
    $strip = New-Object System.Windows.Controls.Border
    $strip.Width = 4; $strip.CornerRadius = New-Object System.Windows.CornerRadius(2); $strip.Margin = New-Object System.Windows.Thickness(6, 8, 0, 8)
    $strip.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, $fore)
    [System.Windows.Controls.DockPanel]::SetDock($strip, 'Left')
    [void]$dock.Children.Add($strip)
    $ic = New-Object System.Windows.Controls.TextBlock
    $ic.Style = $g.Window.FindResource('Glyph'); $ic.Text = [string][char]$glyph; $ic.FontSize = 16
    $ic.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $fore)
    $ic.Margin = New-Object System.Windows.Thickness(10, 13, 10, 0); $ic.VerticalAlignment = 'Top'
    [System.Windows.Controls.DockPanel]::SetDock($ic, 'Left')
    [void]$dock.Children.Add($ic)
    $close = New-Object System.Windows.Controls.Button
    $close.Style = $g.Window.FindResource('SubtleButton'); $close.Width = 28; $close.Height = 28; $close.Padding = New-Object System.Windows.Thickness(0)
    $close.Margin = New-Object System.Windows.Thickness(0, 7, 7, 0); $close.VerticalAlignment = 'Top'; $close.ToolTip = 'Dismiss'
    [System.Windows.Automation.AutomationProperties]::SetName($close, 'Dismiss this notice')
    $x = New-Object System.Windows.Controls.TextBlock
    $x.Style = $g.Window.FindResource('CmdGlyph'); $x.Text = [string][char]0xE711; $x.FontSize = 11; $x.Margin = New-Object System.Windows.Thickness(0); $x.HorizontalAlignment = 'Center'
    $close.Content = $x
    [System.Windows.Controls.DockPanel]::SetDock($close, 'Right')
    [void]$dock.Children.Add($close)
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-Object System.Windows.Thickness(0, 11, 4, 12)
    if ($Title) {
        $tt = New-Object System.Windows.Controls.TextBlock
        $tt.Text = $Title; $tt.FontWeight = 'SemiBold'; $tt.TextWrapping = 'Wrap'
        [void]$sp.Children.Add($tt)
    }
    $tx = New-Object System.Windows.Controls.TextBlock
    $tx.Text = $Text; $tx.TextWrapping = 'Wrap'
    $tx.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'B.Text')
    [void]$sp.Children.Add($tx)
    # GX9: an optional action in the notice (for example "Take the tour"); choosing it closes the notice.
    $act = $null
    if ($ActionText -and $null -ne $Action) {
        $act = New-Object System.Windows.Controls.Button
        $act.Style = $g.Window.FindResource('LinkButton'); $act.Content = $ActionText; $act.HorizontalAlignment = 'Left'; $act.Margin = New-Object System.Windows.Thickness(0, 6, 0, 0)
        [System.Windows.Automation.AutomationProperties]::SetName($act, $ActionText)
        [void]$sp.Children.Add($act)
    }
    [void]$dock.Children.Add($sp)
    $card.Child = $dock
    $name = $Text; if ($Title) { $name = '{0}: {1}' -f $Title, $Text }
    [System.Windows.Automation.AutomationProperties]::SetName($card, $name)
    try { [System.Windows.Automation.AutomationProperties]::SetLiveSetting($card, [System.Windows.Automation.AutomationLiveSetting]::Polite) } catch { $null = $_ }
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromSeconds($Seconds)
    $state = @{ Card = $card; Host = $toastHost; Timer = $timer }
    $state.Action = $Action
    $timer.Tag = $state; $card.Tag = $state; $close.Tag = $state
    if ($null -ne $act) { $act.Tag = $state; $act.Add_Click({ param($s, $e) $st = $s.Tag; $st.Timer.Stop(); if ($st.Host.Children.Contains($st.Card)) { $st.Host.Children.Remove($st.Card) }; $e.Handled = $true; try { & $st.Action } catch { $null = $_ } }) }
    $timer.Add_Tick({ param($s, $e) $st = $s.Tag; $s.Stop(); if ($st.Host.Children.Contains($st.Card)) { $st.Host.Children.Remove($st.Card) } })
    $close.Add_Click({ param($s, $e) $st = $s.Tag; $st.Timer.Stop(); if ($st.Host.Children.Contains($st.Card)) { $st.Host.Children.Remove($st.Card) }; $e.Handled = $true })
    $card.Add_MouseEnter({ param($s, $e) $s.Tag.Timer.Stop() })
    $card.Add_MouseLeave({ param($s, $e) $s.Tag.Timer.Start() })
    [void]$toastHost.Children.Add($card)
    while ($toastHost.Children.Count -gt 3) { $old = $toastHost.Children[0]; try { $old.Tag.Timer.Stop() } catch { $null = $_ }; $toastHost.Children.RemoveAt(0) }
    if (-not (Test-MspkiGuiReducedMotion)) {
        $card.Opacity = 0
        $fade = New-Object System.Windows.Media.Animation.DoubleAnimation(0, 1, (New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds(160))))
        $card.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
    }
    try {
        $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($card)
        if ($null -ne $peer) { $peer.RaiseAutomationEvent([System.Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged) }
    }
    catch { $null = $_ }
    $timer.Start()
    $g.LastToast = $name
    return $true
}

function Clear-MspkiGuiHeadNote {
    # Takes a note out of the heading of the Overview (Kind Run or Tour).
    param([Parameter(Mandatory = $true)][ValidateSet('Run', 'Tour')][string]$Kind)
    $g = $script:MspkiGui
    if ($null -eq $g -or $null -eq $g.Ui -or -not $g.Ui.ContainsKey('HeadNotes')) { return }
    foreach ($c in @($g.Ui.HeadNotes.Children)) { if ([string]$c.Tag.Kind -eq $Kind) { if ($null -ne $c.Tag.Timer) { $c.Tag.Timer.Stop() }; $g.Ui.HeadNotes.Children.Remove($c) } }
}

function Show-MspkiGuiHeadNote {
    <#
    .SYNOPSIS
    C5-27: a one-line note at the right of the Overview's heading, where nothing can be chosen: it never lies over the actions as a notice
    does. The end of a run stays for 8 seconds (longer while the mouse is over it); the offer of the tour stays until it is taken, closed
    or a run starts, because it covers nothing. One note of each kind. Returns false when the window is not on screen yet.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][ValidateSet('Run', 'Tour')][string]$Kind, [Parameter(Mandatory = $true)][string]$Title, [Parameter(Mandatory = $true)][string]$Text,
        [ValidateSet('Info', 'Good', 'Warn')][string]$Tone = 'Info', [string]$ActionText = '', [scriptblock]$Action = $null, [string]$SecondActionText = '', [scriptblock]$SecondAction = $null)
    $g = $script:MspkiGui
    if ($null -eq $g -or $null -eq $g.Ui -or -not $g.Ui.ContainsKey('HeadNotes') -or -not $g.Window.IsVisible) { return $false }
    Clear-MspkiGuiHeadNote -Kind $Kind
    $fore = @{ Info = 'B.InfoFore'; Good = 'B.GoodFore'; Warn = 'B.WarnFore' }[$Tone]
    $glyph = @{ Info = 0xE946; Good = 0xE73E; Warn = 0xE7BA }[$Tone]
    $note = New-Object System.Windows.Controls.StackPanel
    $note.Orientation = 'Horizontal'; $note.Height = 24; $note.Margin = New-Object System.Windows.Thickness(16, 0, 0, 0); $note.Background = [System.Windows.Media.Brushes]::Transparent
    $ic = New-Object System.Windows.Controls.TextBlock
    $ic.Style = $g.Window.FindResource('Glyph'); $ic.Text = [string][char]$glyph; $ic.FontSize = 14; $ic.VerticalAlignment = 'Center'; $ic.Margin = New-Object System.Windows.Thickness(0, 0, 6, 0)
    $ic.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $fore)
    $tt = New-Object System.Windows.Controls.TextBlock
    $tt.Text = $Title; $tt.FontWeight = 'SemiBold'; $tt.VerticalAlignment = 'Center'; $tt.Margin = New-Object System.Windows.Thickness(0, 0, 8, 0)
    $tx = New-Object System.Windows.Controls.TextBlock
    $tx.Text = $Text; $tx.VerticalAlignment = 'Center'; $tx.TextTrimming = 'CharacterEllipsis'; $tx.MaxWidth = 330; $tx.ToolTip = $Text
    foreach ($x in $ic, $tt, $tx) { [void]$note.Children.Add($x) }
    $state = @{ Kind = $Kind; Action = $Action; Timer = $null }
    $note.Tag = $state
    if ($ActionText -and $null -ne $Action) {
        $act = New-Object System.Windows.Controls.Button
        $act.Style = $g.Window.FindResource('LinkButton'); $act.Content = $ActionText; $act.VerticalAlignment = 'Center'; $act.Margin = New-Object System.Windows.Thickness(10, 0, 0, 0); $act.Tag = $state
        $act.Add_Click({ param($s, $e) $st = $s.Tag; $e.Handled = $true; Clear-MspkiGuiHeadNote -Kind $st.Kind; try { & $st.Action } catch { $null = $_ } })
        [void]$note.Children.Add($act)
    }
    # GUI-10: a second link (the offer "New here?" has two ways in).
    if ($SecondActionText -and $null -ne $SecondAction) {
        $act2 = New-Object System.Windows.Controls.Button
        $act2.Style = $g.Window.FindResource('LinkButton'); $act2.Content = $SecondActionText; $act2.VerticalAlignment = 'Center'; $act2.Margin = New-Object System.Windows.Thickness(12, 0, 0, 0); $act2.Tag = @{ Kind = $Kind; Action = $SecondAction; Timer = $null }
        $act2.Add_Click({ param($s, $e) $st = $s.Tag; $e.Handled = $true; Clear-MspkiGuiHeadNote -Kind $st.Kind; try { & $st.Action } catch { $null = $_ } })
        [void]$note.Children.Add($act2)
    }
    $close = New-Object System.Windows.Controls.Button
    $close.Style = $g.Window.FindResource('SubtleButton'); $close.Width = 24; $close.Height = 24; $close.MinHeight = 24; $close.Padding = New-Object System.Windows.Thickness(0); $close.Margin = New-Object System.Windows.Thickness(6, 0, 0, 0)
    $close.ToolTip = 'Dismiss'; $close.Tag = $state
    [System.Windows.Automation.AutomationProperties]::SetName($close, ('Dismiss: {0}' -f $Title))
    $x = New-Object System.Windows.Controls.TextBlock
    $x.Style = $g.Window.FindResource('CmdGlyph'); $x.Text = [string][char]0xE711; $x.FontSize = 10; $x.Margin = New-Object System.Windows.Thickness(0); $x.HorizontalAlignment = 'Center'
    $close.Content = $x
    $close.Add_Click({ param($s, $e) $e.Handled = $true; Clear-MspkiGuiHeadNote -Kind $s.Tag.Kind })
    [void]$note.Children.Add($close)
    [System.Windows.Automation.AutomationProperties]::SetName($note, ('{0}: {1}' -f $Title, $Text))
    try { [System.Windows.Automation.AutomationProperties]::SetLiveSetting($tx, [System.Windows.Automation.AutomationLiveSetting]::Polite); [System.Windows.Automation.AutomationProperties]::SetName($tx, ('{0}: {1}' -f $Title, $Text)) } catch { $null = $_ }
    if ($Kind -eq 'Run') {
        $timer = New-Object System.Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromSeconds(8)
        $state.Timer = $timer
        $timer.Add_Tick({ param($s, $e) $s.Stop(); Clear-MspkiGuiHeadNote -Kind Run })
        $note.Add_MouseEnter({ param($s, $e) $s.Tag.Timer.Stop() })
        $note.Add_MouseLeave({ param($s, $e) $s.Tag.Timer.Start() })
        $timer.Start()
    }
    [void]$g.Ui.HeadNotes.Children.Add($note)
    try { $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($tx); if ($null -ne $peer) { $peer.RaiseAutomationEvent([System.Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged) } } catch { $null = $_ }
    return $true
}

function Get-MspkiGuiCommandAvailability {
    <#
    .SYNOPSIS
    Which palette commands can run now, read from the window's own buttons and state.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    return @{
        run = [bool]$ui.BtnRun.IsEnabled; cancel = [bool]$ui.BtnCancel.IsEnabled; open = [bool]$ui.BtnOpenResults.IsEnabled
        report = [bool]$ui.BtnOpenReport.IsEnabled; folder = [bool]$ui.BtnOpenFolder.IsEnabled; export = ($g.Rows.Count -gt 0); mapfit = ($null -ne $g.MapPageDrawn); mapreplay = ($null -ne $g.MapPageDrawn); mapexport = ($null -ne $g.MapPageDrawn); mapproblems = ($null -ne $g.MapPageDrawn)
        actions = ($null -ne $g.Actions -and @($g.Actions).Count -gt 0); score = ($null -ne $g.Score -and [bool]$g.Score.HasScore)
        fixfindings = ($null -ne $g.FixMap -and $g.FixMap.Count -gt 0)
        options = [bool]$ui.ExpOptions.IsEnabled; copylog = (@($ui.LogList.Items).Count -gt 0)
        migchoose = ($null -ne $g.Data -and $null -eq $g.Run); miganswer = ($null -ne $g.Migration -and $null -ne $g.Migration.View); migdepends = ($null -ne $g.Migration -and $null -ne $g.Migration.View); migmap = ($null -ne $g.Migration -and $null -ne $g.Migration.View)
        migrunbook = ($null -ne $g.Migration -and $null -ne $g.Migration.View); migprove = ($null -ne $g.Migration -and $null -ne $g.Migration.View); migexport = ($null -ne $g.Migration -and $null -ne $g.Migration.View -and -not $g.Migration.Loaded)
        tlcerts = ($null -ne $g.TlModel -and [int]$g.TlModel.CertCount -gt 0); tlcrls = ($null -ne $g.TlModel -and [int]$g.TlModel.CrlCount -gt 0); tlchain = (@($g.TlChainIds).Count -gt 0)
        histprev = (Test-MspkiGuiHistoryCanComparePrevious); histrefresh = $true; tour = ($ui.PanelResults.Visibility -eq 'Visible'); execsummary = ($null -ne $g.Score)
        pkihier = ($null -ne $g.Pki); pkitpl = ($null -ne $g.Pki); pkiissued = ($null -ne $g.Pki)
        watchlist = $true; rights = $true; thresholds = ($null -eq $g.Run); localcerts = ($null -ne $g.Pki); runthresholds = ($null -ne $g.Data -and $null -ne $g.Data.RunInfo)
        pkiexport = ($null -ne $g.Pki -and $null -ne $g.Pki.MatrixView -and [int]$g.Pki.MatrixView.Count -gt 0); pkiissuedexport = ($null -ne $g.Pki -and [bool]$g.PkiIssued.Loaded -and [int]$g.PkiIssued.Shown -gt 0)
    }
}

function Set-MspkiGuiServiceColumn {
    # GUI-2 C2: the service cards in one column, or in two when the list is wide enough (Split-MspkiGuiServiceColumn). The lists are bound
    # again only when the number of columns changes (or -Force: new cards).
    param([switch]$Force)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $s = Split-MspkiGuiServiceColumn -Cards @($g.SvcCards | Where-Object { $null -ne $_ }) -Width ([double]$ui.SvcScroll.ActualWidth)
    if (-not $Force -and [int]$g.SvcColumns -eq [int]$s.Columns) { return }
    $g.SvcColumns = [int]$s.Columns
    $two = ([int]$s.Columns -eq 2)
    $ui.SvcGapCol.Width = New-Object System.Windows.GridLength($(if ($two) { 16 } else { 0 }))
    $ui.SvcRightCol.Width = $(if ($two) { New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star) } else { New-Object System.Windows.GridLength(0) })
    $ui.SvcList.ItemsSource = @($s.Left)
    $ui.SvcList2.ItemsSource = @($s.Right)
    $ui.SvcList2.Visibility = $(if ($two) { 'Visible' } else { 'Collapsed' })
}

function Update-MspkiGuiPalette {
    <#
    .SYNOPSIS
    Fills the palette's result list for the text in its search box; the first result is selected.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $max = 200
    # GUI-2 C4: the entries of the page the palette was opened on come first among equally good matches.
    $page = ''; if ($null -ne $ui.Tabs.SelectedItem) { $page = [string]$ui.Tabs.SelectedItem.Name }
    $r = @(Find-MspkiGuiPaletteItem -Query ([string]$ui.PaletteText.Text) -Fixed @($g.PaletteFixed) -Items @($g.PaletteItems) -Max $max -Page $page)
    $ui.PaletteList.ItemsSource = $r
    if ($r.Count -gt 0) { $ui.PaletteList.SelectedIndex = 0; $ui.PaletteList.ScrollIntoView($r[0]) }
    $ui.PaletteEmpty.Visibility = $(if ($r.Count -eq 0) { 'Visible' } else { 'Collapsed' })
    $ui.PaletteCount.Text = $(if ($r.Count -ge $max) { 'First {0} results' -f $max } else { Format-MspkiGuiCount -Count $r.Count -Singular 'result' })
}

function Open-MspkiGuiPalette {
    <#
    .SYNOPSIS
    Opens the command palette over the window and puts the cursor in its search box. Remembers where the focus was, for Esc.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $g.PaletteReturn = [System.Windows.Input.Keyboard]::FocusedElement
    $g.PaletteFixed = @(Get-MspkiGuiPaletteCommand -Available (Get-MspkiGuiCommandAvailability)) + @(Get-MspkiGuiPalettePage)
    $g.PaletteSilent = $true
    $ui.PaletteText.Text = ''
    $g.PaletteSilent = $false
    Update-MspkiGuiPalette
    $ui.PaletteLayer.Visibility = 'Visible'
    [void]$ui.PaletteText.Focus()
    [void][System.Windows.Input.Keyboard]::Focus($ui.PaletteText)
    $sw.Stop()
    $g.PaletteOpenMs = $sw.Elapsed.TotalMilliseconds
}

function Close-MspkiGuiPalette {
    <#
    .SYNOPSIS
    Closes the palette. Unless -NoReturn, the focus goes back to where it was before the palette opened.
    #>
    [CmdletBinding()]
    param([switch]$NoReturn)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -ne $g.PaletteTimer) { $g.PaletteTimer.Stop() }
    $ui.PaletteLayer.Visibility = 'Collapsed'
    $back = $g.PaletteReturn
    $g.PaletteReturn = $null
    if ($NoReturn) { return }
    if ($null -ne $back -and $back -is [System.Windows.UIElement] -and $back.IsVisible -and $back.Focusable) { [void][System.Windows.Input.Keyboard]::Focus($back) }
    else { [void]$ui.NavList.Focus() }
}

function Move-MspkiGuiPaletteSelection {
    [CmdletBinding()]
    param([int]$By)
    $l = $script:MspkiGui.Ui.PaletteList
    $n = @($l.ItemsSource).Count
    if ($n -eq 0) { return }
    $i = [Math]::Max(0, [Math]::Min($n - 1, $l.SelectedIndex + $By))
    $l.SelectedIndex = $i
    $l.ScrollIntoView($l.SelectedItem)
}

function Invoke-MspkiGuiCommand {
    <#
    .SYNOPSIS
    Runs one window command by name (the palette's "cmd:<name>"). A command bar button is clicked as the user would, so the palette and
    the button always do the same thing.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Name)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $click = { param($b) if ($b.IsEnabled) { $b.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } }
    switch ($Name) {
        'run' { & $click $ui.BtnRun }
        'cancel' { & $click $ui.BtnCancel }
        'open' { & $click $ui.BtnOpenResults }
        'report' { & $click $ui.BtnOpenReport }
        'folder' { & $click $ui.BtnOpenFolder }
        'export' { Select-MspkiGuiTab -Index 1; Export-MspkiGuiFilteredView }
        'actions' { Select-MspkiGuiTab -Index 0; Show-MspkiGuiAllActions }
        'fixfindings' { Set-MspkiGuiFixFilter -On $true }
        'score' { Select-MspkiGuiTab -Index 0; & $click $ui.BtnScoreHow }
        'options' { $ui.ExpOptions.IsExpanded = $true; [void]$ui.ExpOptions.Focus() }
        'themeauto' { Set-MspkiGuiTheme -Mode Auto }
        'themelight' { Set-MspkiGuiTheme -Mode Light }
        'themedark' { Set-MspkiGuiTheme -Mode Dark }
        'mapfit' { Select-MspkiGuiTab -Index 2; $ui.RbMapCanvas.IsChecked = $true; Set-MspkiGuiMapFit }
        'mapreplay' { Select-MspkiGuiTab -Index 2; $ui.RbMapCanvas.IsChecked = $true; Start-MspkiGuiMapReplay }
        'tlcerts' { Select-MspkiGuiTab -Index 3; $ui.RbTlCerts.IsChecked = $true; Set-MspkiGuiFocusLater -Element $ui.TlList }
        'tlcrls' { Select-MspkiGuiTab -Index 3; $ui.RbTlCrls.IsChecked = $true; Set-MspkiGuiFocusLater -Element $ui.TlList }
        'tlchain' { Select-MspkiGuiTab -Index 3; $ui.RbTlChain.IsChecked = $true; Set-MspkiGuiFocusLater -Element $ui.FltTlChain }
        'histprev' { Select-MspkiGuiTab -Index 6; Invoke-MspkiGuiHistoryComparePrevious; Set-MspkiGuiFocusLater -Element $ui.HistList }
        'histrefresh' { Select-MspkiGuiTab -Index 6; Update-MspkiGuiHistoryPage -Force; Set-MspkiGuiFocusLater -Element $ui.HistList }
        'tour' { Start-MspkiGuiTour }
        'learnpath' { Open-MspkiGuiLearningPath }
        'keys' { [void](Open-MspkiGuiKeySheet) }
        'pkihier' { Select-MspkiGuiTab -Index 9; Set-MspkiGuiPkiView -Mode Hierarchy; Set-MspkiGuiFocusLater -Element $ui.PkiHierList }
        'pkitpl' { Select-MspkiGuiTab -Index 9; Set-MspkiGuiPkiView -Mode Templates; Set-MspkiGuiFocusLater -Element $ui.PkiGrid }
        'pkiissued' { Select-MspkiGuiTab -Index 9; Set-MspkiGuiPkiView -Mode Issued; Set-MspkiGuiFocusLater -Element $(if ($ui.PkiIssuedData.Visibility -eq 'Visible') { $ui.FltPkiIssued } else { $ui.BtnPkiIssuedAction }) }
        'pkiexport' { Select-MspkiGuiTab -Index 9; Set-MspkiGuiPkiView -Mode Templates; [void](Export-MspkiGuiPkiView -Grid Templates) }
        # GUI-7 Priority 3: the watch-list, this computer's certificates, the thresholds and the rights table.
        'watchlist' { Show-MspkiGuiWatchList }
        'localcerts' { Select-MspkiGuiTab -Index 9; Set-MspkiGuiPkiView -Mode Local; Set-MspkiGuiFocusLater -Element $ui.PkiLocalList }
        'thresholds' { [void](Open-MspkiGuiThresholdSheet) }
        'runthresholds' { [void](Open-MspkiGuiThresholdSheet -OfRun) }
        'rights' { [void](Open-MspkiGuiRightsSheet) }
        'pkiissuedexport' { Select-MspkiGuiTab -Index 9; Set-MspkiGuiPkiView -Mode Issued; [void](Export-MspkiGuiPkiView -Grid Issued) }
        'execsummary' { [void](Invoke-MspkiGuiExecutiveSummary) }
        'about' {
            $about = Get-MspkiGuiAboutText -Build $g.Build -RunInfo $(if ($null -ne $g.Data) { $g.Data.RunInfo } else { $null }) -PsVersion ([string]$PSVersionTable.PSVersion)
            $copied = Set-MspkiGuiClipboard -Text $about
            [void](Show-MspkiGuiToast -Title 'About MSPKI Health Check' -Text ($about + $(if ($copied) { [Environment]::NewLine + 'Copied to the clipboard: paste it into your report.' } else { '' })) -Tone Info -Seconds 12)
        }
        'explain' { Set-MspkiGuiExplainMode -On (-not [bool]$ui.TglExplain.IsChecked) }
        'mapexport' { Select-MspkiGuiTab -Index 2; $ui.RbMapCanvas.IsChecked = $true; Export-MspkiGuiMapPng }
        'mapproblems' { Select-MspkiGuiTab -Index 2; $ui.RbMapCanvas.IsChecked = $true; $ui.ChkMapProblems.IsChecked = $true; $g.MapExpanded = @{}; Update-MspkiGuiMapPage -Fit }
        # MIG-GUI: the planner's steps, its view of the map and its export.
        { $_ -in @('migchoose', 'miganswer', 'migdepends', 'migmap', 'migrunbook', 'migprove', 'migexport') } { Invoke-MspkiGuiMigrationCommand -Name $Name }
        'copylog' { & $click $ui.BtnCopyLog; if (@($ui.LogList.Items).Count -gt 0) { [void](Show-MspkiGuiToast -Text 'The run log is on the clipboard.' -Tone Good) } }
    }
}

function Set-MspkiGuiItemFocus {
    <#
    .SYNOPSIS
    Puts the keyboard focus on the selected row of a list, or on a cell of the selected row of a grid (its current cell, else the first
    column), so that the arrow keys continue from it at once. A grid that holds the focus only as a whole does not move with the arrows.
    Returns $true when a row or a cell took the focus.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Element)
    if ($Element -is [System.Windows.Controls.DataGrid]) {
        $it = $Element.SelectedItem
        if ($null -eq $it -and $Element.Items.Count -gt 0) { $it = $Element.Items[0] }
        if ($null -eq $it) { return $false }
        $col = $Element.CurrentCell.Column
        if ($null -eq $col -or $col.Visibility -ne [System.Windows.Visibility]::Visible) { $col = @($Element.Columns | Where-Object { $_.Visibility -eq [System.Windows.Visibility]::Visible } | Sort-Object DisplayIndex)[0] }
        if ($null -eq $col) { return $false }
        $Element.ScrollIntoView($it, $col); $Element.UpdateLayout()
        $row = $Element.ItemContainerGenerator.ContainerFromItem($it)
        if ($null -eq $row) { return $false }
        $q = New-Object System.Collections.Queue; $q.Enqueue($row)
        while ($q.Count -gt 0) {
            $v = $q.Dequeue()
            if ($v -is [System.Windows.Controls.DataGridCell] -and $v.Column -eq $col) { return ([System.Windows.Input.Keyboard]::Focus($v) -eq $v) }
            if ($v -is [System.Windows.Media.Visual]) { for ($k = 0; $k -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v); $k++) { $q.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($v, $k)) } }
        }
        return ([System.Windows.Input.Keyboard]::Focus($row) -eq $row)
    }
    if ($Element -is [System.Windows.Controls.ListBox]) {
        $it = $Element.SelectedItem
        if ($null -eq $it) { return $false }
        $Element.ScrollIntoView($it); $Element.UpdateLayout()
        $row = $Element.ItemContainerGenerator.ContainerFromItem($it)
        if ($null -ne $row) { return ([System.Windows.Input.Keyboard]::Focus($row) -eq $row) }
    }
    return $false
}

function Set-MspkiGuiFocusLater {
    <#
    .SYNOPSIS
    Gives an element the keyboard focus once the page it is on has been laid out (a page that was just selected is not focusable yet).
    For a list, the selected row gets the focus so that the arrow keys continue from it.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Element)
    $script:MspkiGuiFocusTarget = $Element
    $cb = [System.Action]{
        $el = $script:MspkiGuiFocusTarget
        if ($null -eq $el) { return }
        $el.UpdateLayout()
        $done = $false
        if ($el -is [System.Windows.Controls.ListBox] -or $el -is [System.Windows.Controls.DataGrid]) { $done = [bool](Set-MspkiGuiItemFocus -Element $el) }
        if (-not $done) { [void][System.Windows.Input.Keyboard]::Focus($el) }
    }
    [void]$script:MspkiGui.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, $cb)
    # GUI-7 W-31: when the element that held the focus goes away (the palette closes; a list is drawn again), Windows hands the focus
    # to the window itself a moment later, and the keyboard was then four F6 presses away from the finding. Once everything has
    # settled, a focus that is on nothing, on the window or on something hidden goes to the element that was asked for. A focus that
    # is on a real control (a sheet that opened meanwhile) is left alone.
    $again = [System.Action]{
        $el = $script:MspkiGuiFocusTarget
        if ($null -eq $el -or -not $el.IsVisible) { return }
        $fe = [System.Windows.Input.Keyboard]::FocusedElement
        if ($null -ne $fe -and $fe -isnot [System.Windows.Window] -and ($fe -isnot [System.Windows.UIElement] -or $fe.IsVisible)) { return }
        $el.UpdateLayout()
        $done = $false
        if ($el -is [System.Windows.Controls.ListBox] -or $el -is [System.Windows.Controls.DataGrid]) { $done = [bool](Set-MspkiGuiItemFocus -Element $el) }
        if (-not $done) { [void][System.Windows.Input.Keyboard]::Focus($el) }
    }
    [void]$script:MspkiGui.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::ContextIdle, $again)
}

function Invoke-MspkiGuiPaletteAction {    <#
    .SYNOPSIS
    Opens what a palette item stands for: a page, a command, an object (Objects page) or a finding (Findings page, walkthrough in view).
    Only these fixed keys are understood: the text typed in the palette is a search, never a command.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Action)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if (-not $Action) { return }
    if ($Action -match '^page:(\d+)$') { Close-MspkiGuiPalette -NoReturn; Select-MspkiGuiTab -Index ([int]$Matches[1]); Set-MspkiGuiFocusLater -Element $ui.NavList; return }
    if ($Action -match '^cmd:([a-z]+)$') { Close-MspkiGuiPalette; Invoke-MspkiGuiCommand -Name $Matches[1]; return }
    if ($Action -match '^finding:(.+)$') { Close-MspkiGuiPalette -NoReturn; Show-MspkiGuiFinding -Id $Matches[1]; Set-MspkiGuiFocusLater -Element $ui.FindingsGrid; return }
    # GUI-2 B2: the fix-script screen of a finding (the finding is selected on the Findings page first, so closing the screen lands there).
    if ($Action -match '^fix:(.+)$') { Close-MspkiGuiPalette -NoReturn; Show-MspkiGuiFinding -Id $Matches[1]; [void](Open-MspkiGuiFixFinding -FindingId $Matches[1]); return }
    if ($Action -match '^ent:(.+)$') { Close-MspkiGuiPalette -NoReturn; Show-MspkiGuiObject -Id $Matches[1]; Set-MspkiGuiFocusLater -Element $ui.ObjList; return }
    # GUI-1: a CA or a template of the "CAs and templates" page.
    # FINISH-1 Part C: "Can <CA> be retired?" (the Decommission readiness view of the "CAs and templates" page).
    if ($Action -match '^pki:retire:(.+)$') { $k = $Matches[1]; Close-MspkiGuiPalette -NoReturn; Open-MspkiGuiPkiRetire -Key $k; return }
    if ($Action -match '^pki:(ca|tpl):(.+)$') { Close-MspkiGuiPalette -NoReturn; Open-MspkiGuiPkiItem -What ('{0}:{1}' -f $Matches[1], $Matches[2]); return }
    # FIX-3 B4: an issued-certificate summary tile: the issued view with that tile's filter, as selecting the tile does.
    # FINISH-1 B3 (AUDIT-6A A6A-37): a chip of the template matrix ("On no CA", "AD and the CA disagree", "With findings").
    if ($Action -match '^pki:c:(Nowhere|Disagree|Risks)$') {
        $chip = $Matches[1]
        Close-MspkiGuiPalette -NoReturn; Select-MspkiGuiTab -Index 9; Set-MspkiGuiPkiView -Mode Templates
        Clear-MspkiGuiPkiMatrixFilter; Set-MspkiGuiPkiChip -Chip $chip; Set-MspkiGuiFocusLater -Element $ui.PkiGrid; return
    }
    # FINISH-1 Part C: the Addresses view (all, failing, not contacted).
    if ($Action -match '^pki:a:(all|failing|notcontacted)$') {
        $what = $Matches[1]
        Close-MspkiGuiPalette -NoReturn; Select-MspkiGuiTab -Index 9; Set-MspkiGuiPkiAddressQuick -What $what
        Set-MspkiGuiFocusLater -Element $ui.PkiAddrGrid; return
    }
    if ($Action -match '^pki:q:([a-z0-9]+)$') {
        $tag = 'q:' + $Matches[1]
        Close-MspkiGuiPalette -NoReturn; Select-MspkiGuiTab -Index 9; Set-MspkiGuiPkiView -Mode Issued
        Set-MspkiGuiPkiIssuedQuick -Tag $tag; Set-MspkiGuiFocusLater -Element $ui.PkiIssuedGrid; return
    }
}

function Move-MspkiGuiRegionFocus {
    <#
    .SYNOPSIS
    F6 / Shift+F6: moves the keyboard focus between the regions of the window: navigation, command bar, the page, its details pane.
    #>
    [CmdletBinding()]
    param([switch]$Back)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $sel = $ui.Tabs.SelectedItem
    $content = $null; $details = $null
    if ($sel -eq $ui.TabSummary) { $content = $ui.PanelResults; if ($ui.PanelResults.Visibility -ne 'Visible') { $content = $ui.BtnWelcomeRun } }
    elseif ($sel -eq $ui.TabFindings) { $content = $ui.FindingsGrid; $details = $ui.FindingHost }
    elseif ($sel -eq $ui.TabMap -and $ui.MapMigPanel.IsVisible) { $content = $(if ($ui.MapMigBody.IsVisible) { $ui.MapMigNodes } else { $ui.BtnMapMigPlan }); $details = $(if ($ui.MapMigNodePane.IsVisible) { $ui.BtnMapMigBack } elseif ($ui.MapMigSeqPane.IsVisible) { $ui.MapMigSeq } else { $null }) }
    elseif ($sel -eq $ui.TabMap) { $content = $(if ($ui.MapTreePanel.IsVisible) { $ui.MapTree } else { $ui.MapViewport }); $details = $ui.MapHost }
    elseif ($sel -eq $ui.TabTimeline) { $content = $(if ($ui.TlChainScroll.IsVisible) { $ui.FltTlChain } else { $ui.TlList }); $details = $ui.TimelineHost }
    elseif ($sel -eq $ui.TabLog) { $content = $ui.LogList }
    elseif ($sel -eq $ui.TabLearn) { $content = $ui.LearnList; $details = $ui.LearnDetailScroll }
    elseif ($sel -eq $ui.TabQuantum) { $content = $(if ($ui.QrScroll.IsVisible) { $ui.QrScroll } else { $null }) }
    elseif ($sel -eq $ui.TabMigration) { $content = $(if ($ui.MgBody.IsVisible) { $ui.RbMgChoose } elseif ($ui.BtnMgEmptyRun.IsVisible) { $ui.BtnMgEmptyRun } else { $null }); $details = $(if ($ui.MgRunbook.IsVisible) { $ui.MgSteps } else { $null }) }
    elseif ($sel -eq $ui.TabHistory) { $content = $ui.HistList; $details = $(if ($ui.HistCmpScroll.IsVisible) { $ui.HistCmpScroll } else { $null }) }
    elseif ($sel -eq $ui.TabObjects) { $content = $ui.ObjList; $details = $ui.ObjHost }
    elseif ($sel -eq $ui.TabServices) { $content = $ui.SvcList; $details = $ui.SvcHost }
    elseif ($sel -eq $ui.TabPki) {
        $details = $ui.PkiHost
        if ($ui.PkiEmptyPanel.IsVisible) { $content = $ui.BtnPkiRun; $details = $null }
        elseif ($ui.PkiTplPanel.IsVisible) { $content = $ui.PkiGrid }
        elseif ($ui.PkiIssuedPanel.IsVisible) { $content = $(if ($ui.PkiIssuedData.IsVisible) { $ui.PkiIssuedGrid } else { $ui.PkiIssuedState }) }
        elseif ($ui.PkiAddrPanel.IsVisible) { $content = $ui.PkiAddrGrid }
        else { $content = $ui.PkiHierList }
    }
    $bar = $ui.BtnRun; if (-not $bar.IsEnabled) { $bar = $ui.BtnOpenResults }
    $regions = @($ui.NavList, $bar, $content, $details) | Where-Object { $null -ne $_ -and $_.IsVisible }
    if (@($regions).Count -eq 0) { return }
    $cur = -1
    for ($i = 0; $i -lt @($regions).Count; $i++) { if ($regions[$i].IsKeyboardFocusWithin) { $cur = $i; break } }
    if ($regions[0] -eq $ui.NavList -and $cur -lt 0 -and ($ui.BtnRun.IsKeyboardFocusWithin -or $ui.BtnCancel.IsKeyboardFocusWithin -or $ui.BtnOpenResults.IsKeyboardFocusWithin -or $ui.BtnOpenReport.IsKeyboardFocusWithin -or $ui.BtnOpenFolder.IsKeyboardFocusWithin)) { $cur = 1 }
    $step = 1; if ($Back) { $step = -1 }
    $n = @($regions).Count
    $next = $regions[((($cur + $step) % $n) + $n) % $n]
    # A list or a grid takes the focus on its selected row (a grid on a cell of it), so the arrow keys move from there at once.
    # (GUI-7 W-30: the page list too, on the item of the page on show; moving on from there never changes the page.)
    if (($next -is [System.Windows.Controls.ListBox] -or $next -is [System.Windows.Controls.DataGrid]) -and (Set-MspkiGuiItemFocus -Element $next)) { return }
    # FINISH-1 B3 (AUDIT-6A A6A-36): a details pane is a host with no name of its own. The focus goes to the first control inside it
    # (a screen reader then announces that control); the host takes it only when the pane holds nothing that can.
    $isHost = ($next -is [System.Windows.Controls.ContentControl] -and -not $next.IsTabStop -and $next -eq $details)
    if (-not $isHost -and $next.Focusable -and $next.IsEnabled) { [void][System.Windows.Input.Keyboard]::Focus($next) }
    if (-not $next.IsKeyboardFocusWithin) { [void]$next.MoveFocus((New-Object System.Windows.Input.TraversalRequest([System.Windows.Input.FocusNavigationDirection]::First))) }
    if (-not $next.IsKeyboardFocusWithin) {
        $first = $null
        $q = New-Object System.Collections.Queue; $q.Enqueue($next)
        while ($q.Count -gt 0 -and $null -eq $first) {
            $v = $q.Dequeue()
            if ($v -ne $next -and $v -is [System.Windows.UIElement] -and $v.Focusable -and $v.IsVisible -and $v.IsEnabled -and ($v -is [System.Windows.Controls.Control])) { $first = $v; break }
            if ($v -is [System.Windows.Media.Visual]) { for ($k = 0; $k -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v); $k++) { $q.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($v, $k)) } }
        }
        if ($null -ne $first) { [void][System.Windows.Input.Keyboard]::Focus($first) }
    }
    if ($isHost -and -not $next.IsKeyboardFocusWithin -and $next.Focusable -and $next.IsEnabled) { [void][System.Windows.Input.Keyboard]::Focus($next) }
}

function Invoke-MspkiGuiShortcut {
    <#
    .SYNOPSIS
    The window's keyboard shortcuts in one place (the window's PreviewKeyDown calls it; the keyboard replay test calls it directly).
    Returns $true when the key was used. Ctrl+K palette; while it is open Up/Down/PageUp/PageDown move, Enter opens, Esc closes.
    F5 run, Esc clear the focused filter or cancel, Ctrl+1..7 pages, Ctrl+F search, Ctrl+O open, F6 / Shift+F6 regions, Alt+Left back.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Key, [bool]$Ctrl = $false, [bool]$Alt = $false, [bool]$Shift = $false)
    $s = $script:MspkiGui
    $u = $s.Ui
    $palette = ($u.PaletteLayer.Visibility -eq 'Visible')
    if ($Ctrl -and $Key -eq 'K') { if ($palette) { Close-MspkiGuiPalette } else { Open-MspkiGuiPalette }; return $true }
    if ($palette) {
        switch ($Key) {
            'Escape' { Close-MspkiGuiPalette; return $true }
            'Down' { Move-MspkiGuiPaletteSelection -By 1; return $true }
            'Up' { Move-MspkiGuiPaletteSelection -By -1; return $true }
            'PageDown' { Move-MspkiGuiPaletteSelection -By 8; return $true }
            'PageUp' { Move-MspkiGuiPaletteSelection -By -8; return $true }
            'Return' { $it = $u.PaletteList.SelectedItem; if ($null -ne $it) { Invoke-MspkiGuiPaletteAction -Action ([string]$it.Action) }; return $true }
        }
        return $false
    }
    # GUI-2 Part B: the fix-script screen is open. Esc closes it (a popup first); every other shortcut belongs to the page behind it
    # and is not used (Ctrl+C in a text box, Tab and Enter stay with the sheet's own controls).
    if ($null -ne $u.FixLayer -and $u.FixLayer.Visibility -eq 'Visible') {
        if ($Key -eq 'Escape') { [void](Close-MspkiGuiFixSheet); return $true }
        return $false
    }
    # GUI-7 Priority 3: a sheet (CA certificate, thresholds, rights) is open. Esc closes it; every other key belongs to the sheet.
    if ($null -ne $u.SheetLayer -and $u.SheetLayer.Visibility -eq 'Visible') {
        if ($Key -eq 'Escape') { [void](Close-MspkiGuiSheet); return $true }
        return $false
    }
    if ($Key -eq 'F5' -and $u.BtnRun.IsEnabled) { Start-MspkiGuiRun; return $true }
    if ($Key -eq 'F6') { Move-MspkiGuiRegionFocus -Back:$Shift; return $true }
    if ($Key -eq 'Escape') {
        # B-7: Esc closes the score explanation first.
        if (Close-MspkiGuiPopup -FocusButton) { return $true }
        $f = [System.Windows.Input.Keyboard]::FocusedElement
        # A5-22: Esc clears the search box that has the focus on every page (Learn and the two of "CAs and templates" included).
        foreach ($box in @($u.FltText, $u.FltLog, $u.FltObj, $u.FltMap, $u.FltLearn, $u.FltPki, $u.FltPkiIssued, $u.FltPkiAddr, $u.FltQr)) { if ($null -ne $box -and $f -eq $box -and $box.Text) { $box.Text = ''; return $true } }
        # MIG-GUI: in the Migration view Esc closes the object that is open beside the map.
        if ($u.Tabs.SelectedItem -eq $u.TabMap -and $u.MapMigPanel.IsVisible -and $null -eq $s.Run) { if ((Get-MspkiGuiMigrationState).MapNode) { Select-MspkiGuiMigrationNode -Id ''; return $true }; return $false }
        # On the map: Esc first clears the search, then the filters (the focus stays where it is).
        if ($u.Tabs.SelectedItem -eq $u.TabMap -and $null -eq $s.Run -and $null -ne $s.MapPageModel -and ($u.FltMap.Text -or $s.MapPageModel.Filtered)) { if ($u.FltMap.Text) { $u.FltMap.Text = '' } else { Clear-MspkiGuiMapFilter }; return $true }
        if ($null -ne $s.Run) { Request-MspkiGuiCancel; return $true }
        return $false
    }
    if ($Alt -and $Key -eq 'Left') {
        $sel = $u.Tabs.SelectedItem
        $h = ''
        if ($sel -eq $u.TabFindings) { $h = 'FindingHost' } elseif ($sel -eq $u.TabMap) { $h = 'MapHost' } elseif ($sel -eq $u.TabObjects) { $h = 'ObjHost' } elseif ($sel -eq $u.TabServices) { $h = 'SvcHost' } elseif ($sel -eq $u.TabTimeline) { $h = 'TimelineHost' }
        if ($sel -eq $u.TabPki -and $null -ne $u.PkiHost.Content) { Invoke-MspkiGuiPkiPaneCommand -Tag 'Back'; return $true }
        if ($h -and $null -ne $u[$h].Content) { Invoke-MspkiGuiPaneCommand -HostName $h -Tag 'Back'; return $true }
        return $false
    }
    # F1: the Learn page (the key every Windows user tries for help; GUI-1).
    # GUI-10: Shift+F1 is the list of all keys of the window.
    if ($Key -eq 'F1' -and $Shift -and -not $Ctrl -and -not $Alt) { [void](Open-MspkiGuiKeySheet); return $true }
    if ($Key -eq 'F1' -and -not $Ctrl -and -not $Alt) { Select-MspkiGuiTab -Index 8; return $true }
    if ($Ctrl) {
        # Ctrl+1 to Ctrl+9: the pages in the order of the navigation pane, on the top row and on the number pad (GUI-1, A5-22). The map's
        # Ctrl+0 (fit) is handled below.
        # MIG-GUI (owner decision): the two planning pages have a letter. Ctrl+Shift+Q = Quantum Readiness, Ctrl+Shift+M = Plan a migration.
        if ($Shift -and -not $Alt -and $Key -eq 'Q') { Select-MspkiGuiTab -Index 10; return $true }
        if ($Shift -and -not $Alt -and $Key -eq 'M') { Select-MspkiGuiTab -Index 11; return $true }
        foreach ($p in (Get-MspkiGuiPageList)) { if (@($p.Keys) -contains $Key) { Select-MspkiGuiTab -Index ([int]$p.Index); return $true } }
        switch ($Key) {
            'O' { if ($u.BtnOpenResults.IsEnabled) { Invoke-MspkiGuiOpenDialog } else { Request-MspkiGuiOpenAfterRun }; return $true }
            # MIG-GUI: the same keys zoom and fit the Migration view of the map.
            { $_ -in @('OemPlus', 'Add', 'OemMinus', 'Subtract', 'D0', 'NumPad0') -and $u.Tabs.SelectedItem -eq $u.TabMap -and $u.MapMigPanel.IsVisible } { Set-MspkiGuiMigrationZoom -Mode $(if ($Key -in @('OemPlus', 'Add')) { 'In' } elseif ($Key -in @('OemMinus', 'Subtract')) { 'Out' } else { 'Fit' }); return $true }
            { $_ -in @('OemPlus', 'Add', 'OemMinus', 'Subtract', 'D0', 'NumPad0') -and $u.Tabs.SelectedItem -eq $u.TabMap -and $u.MapCanvasPanel.IsVisible } { [void](Invoke-MspkiGuiMapKey -Key ([System.Windows.Input.Key]$Key)); return $true }
            'F' {
                if ($u.Tabs.SelectedItem -eq $u.TabFindings) { [void]$u.FltText.Focus(); return $true }
                elseif ($u.Tabs.SelectedItem -eq $u.TabLog) { [void]$u.FltLog.Focus(); return $true }
                elseif ($u.Tabs.SelectedItem -eq $u.TabLearn) { [void]$u.FltLearn.Focus(); return $true }
                elseif ($u.Tabs.SelectedItem -eq $u.TabQuantum) { if ($u.QrScroll.IsVisible) { $u.FltQr.BringIntoView(); [void]$u.FltQr.Focus() }; return $true }
                elseif ($u.Tabs.SelectedItem -eq $u.TabObjects) { [void]$u.FltObj.Focus(); return $true }
                elseif ($u.Tabs.SelectedItem -eq $u.TabPki) {
                    # The search of the view on show; the Hierarchy has none, so the Templates view opens with its search.
                    if ($u.PkiIssuedPanel.IsVisible) { if ($u.PkiIssuedData.IsVisible) { [void]$u.FltPkiIssued.Focus() } }
                    elseif ($u.PkiAddrPanel.IsVisible) { if ($u.PkiAddrFilters.IsVisible) { [void]$u.FltPkiAddr.Focus() } }
                    else { if (-not $u.PkiTplPanel.IsVisible) { Set-MspkiGuiPkiView -Mode Templates; $u.PkiTplPanel.UpdateLayout() }; [void]$u.FltPki.Focus() }
                    return $true
                }
                elseif ($u.Tabs.SelectedItem -eq $u.TabMap -and $u.MapMigPanel.IsVisible) { if ($u.MapMigBody.IsVisible) { [void]$u.MapMigSeq.Focus() }; return $true }
                elseif ($u.Tabs.SelectedItem -eq $u.TabMap) { $u.RbMapCanvas.IsChecked = $true; [void]$u.FltMap.Focus(); return $true }
            }
        }
    }
    return $false
}

function Initialize-MspkiGuiApplication {
    <#
    .SYNOPSIS
    Builds the window, wires every control and returns the window (not yet shown). The caller shows it with ShowDialog().
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$ModulePath,
        [Parameter(Mandatory = $true)][string]$XamlPath,
        [Parameter(Mandatory = $true)][string]$OutputPath,
        [string]$OpenResults = '',
        [ValidateSet('Auto', 'Light', 'Dark')][string]$Theme = 'Auto',
        # Developer snapshots (GuiSnapshot.ps1): set before anything is rendered, so no frame shows this session's identity (audit 4 M-2).
        [switch]$SnapshotMode
    )
    # The window compares and writes text the same way on every computer, whatever its language settings (src\Model\Culture.ps1). The process ends
    # with the window, so nothing is restored.
    & (Get-Module -Name MspkiHealthCheck) { [void](Set-MspkiFixedCulture) }
    $w = New-MspkiGuiWindow -XamlPath $XamlPath
    $script:MspkiGui = @{
        Window = $w.Window; Ui = $w.Ui; ModulePath = $ModulePath; OutputRoot = $OutputPath; SnapshotMode = [bool]$SnapshotMode
        Run = $null; Timer = $null; Data = $null; Summary = $null; Rows = (New-Object 'System.Collections.Generic.List[object]'); View = $null; RowById = @{}
        Chips = @(); MapPane = $null; LastExport = ''
        Index = $null; RowHit = $null; ObjHit = $null; PaletteItems = @(); PaletteFixed = @(); PaletteReturn = $null; PaletteTimer = $null; PaletteSilent = $false; PaletteOpenMs = 0; LastToast = ''; ThemeMode = $Theme; ThemeEffective = ''; ThemeTimer = $null; ForceReducedMotion = $false; ObjRows = @(); ObjView = $null; ObjFilter = @{ Text = ''; Type = ''; Attention = $false }; Nav = @{}
        Filter = @{ Text = ''; Status = @(); Category = ''; Confidence = ''; Severity = ''; Area = $null; FixOnly = $false }
        Score = $null; Actions = $null; MapModel = $null; MapDrawn = $null; MapDrawnWidth = 0; MapAnimatePending = $false; MapTotalMs = 0
        Storyboard = $null; AreaFills = $null; ForceMotion = $false
        LogFilter = @{ Text = ''; Level = '' }
        LogRows = (New-Object 'System.Collections.ObjectModel.ObservableCollection[object]'); LogView = $null
        FinishedStages = (New-Object 'System.Collections.Generic.List[string]')
        CurrentStage = ''; CloseRequested = $false; LastFolder = ''
    }
    $g = $script:MspkiGui
    $ui = $g.Ui
    Register-MspkiGuiCrashGuard -Window $g.Window
    # GUI-9 (C3B-05): a selected row carries the selection scope (GuiTheme.ps1); wired before any list gets its rows.
    Register-MspkiGuiSelectionScope -Window $g.Window -Lists @($ui.NavList)

    # Run Log list with its filter
    $ui.LogList.ItemsSource = $g.LogRows
    $g.LogView = [System.Windows.Data.CollectionViewSource]::GetDefaultView($g.LogRows)
    $g.LogView.Filter = [System.Predicate[object]]{
        param($row)
        $f = $script:MspkiGui.LogFilter
        if ($f.Text -and $row.Search.IndexOf($f.Text, [System.StringComparison]::Ordinal) -lt 0) { return $false }
        if ($f.Level -eq 'Warnings and errors' -and $row.Level -notin @('Warning', 'Error')) { return $false }
        if ($f.Level -eq 'Errors only' -and $row.Level -ne 'Error') { return $false }
        return $true
    }
    $ui.FltLogLevel.ItemsSource = @('All levels', 'Warnings and errors', 'Errors only')
    $ui.FltLogLevel.SelectedIndex = 0

    $m = Get-Module -Name MspkiHealthCheck
    # The release stamp (src\BuildInfo.psd1, only in a release zip) names the test build in the title bar; Ctrl+K About gives the rest.
    $g.Build = Get-MspkiGuiBuildInfo -SrcRoot (Split-Path -Parent $PSScriptRoot) -ModuleVersion $(if ($null -ne $m) { [string]$m.Version } else { '' })
    if ($g.Build.Version) { $ui.HdrVersion.Text = 'v{0}' -f $g.Build.Version }
    $ui.TxtOutput.Text = (Format-MspkiGuiShownPath -Path $OutputPath)
    $ui.TxtElapsed.Text = ''
    Clear-MspkiGuiResult
    Update-MspkiGuiLogView
    Update-MspkiGuiOptionsSummary
    Set-MspkiGuiState -Text 'Ready. Press Run to start a health check, or open an earlier results.json.' -State Ready

    $g.Timer = New-Object System.Windows.Threading.DispatcherTimer
    $g.Timer.Interval = [TimeSpan]::FromMilliseconds(200)
    # An exception in a tick stops a DispatcherTimer for good, so the tick catches its own errors (audit 2 M6).
    $g.Timer.Add_Tick({ try { Receive-MspkiGuiProgress } catch { [void](Invoke-MspkiGuiUnhandledError -Exception $_.Exception -Source 'timer') } })

    # Title bar caption buttons (in-box SystemCommands; the title bar itself is the WindowChrome caption area)
    Set-MspkiGuiTheme -Mode $Theme -Force
    Start-MspkiGuiThemeWatch
    $ui.BtnTheme.Add_Click({ Switch-MspkiGuiTheme })
    $ui.BtnMin.Add_Click({ [System.Windows.SystemCommands]::MinimizeWindow($script:MspkiGui.Window) })
    $ui.BtnMax.Add_Click({
        $w = $script:MspkiGui.Window
        if ($w.WindowState -eq [System.Windows.WindowState]::Maximized) { [System.Windows.SystemCommands]::RestoreWindow($w) } else { [System.Windows.SystemCommands]::MaximizeWindow($w) }
    })
    $ui.BtnClose.Add_Click({ $script:MspkiGui.Window.Close() })
    $g.Window.Add_SizeChanged({ Update-MspkiGuiNavMode })

    # Running panel on the Overview
    $ui.BtnRunningLog.Add_Click({ Select-MspkiGuiTab -Index 7 })
    $ui.BtnRunningCancel.Add_Click({ Request-MspkiGuiCancel })

    # Toolbar and welcome buttons

    $ui.BtnRun.Add_Click({ Start-MspkiGuiRun })
    $ui.BtnWelcomeRun.Add_Click({ Start-MspkiGuiRun })
    $ui.BtnCancel.Add_Click({ Request-MspkiGuiCancel })
    $ui.BtnOpenResults.Add_Click({ Invoke-MspkiGuiOpenDialog })
    $ui.BtnWelcomeOpen.Add_Click({ Invoke-MspkiGuiOpenDialog })
    $ui.BtnWelcomeLearn.Add_Click({ Open-MspkiGuiLearningPath })
    $ui.BtnNoteRun.Add_Click({ Start-MspkiGuiRun })
    $ui.BtnErrRun.Add_Click({ Start-MspkiGuiRun })
    $ui.BtnGridClear.Add_Click({ Clear-MspkiGuiFilter })
    $ui.BtnHistRun.Add_Click({ Start-MspkiGuiRun })
    $ui.BtnExecSummary.Add_Click({ [void](Invoke-MspkiGuiExecutiveSummary) })
    $ui.BtnOptionsRun.Add_Click({ $script:MspkiGui.Ui.ExpOptions.IsExpanded = $false; Start-MspkiGuiRun })
    $ui.BtnOptionsClose.Add_Click({ $script:MspkiGui.Ui.ExpOptions.IsExpanded = $false })
    $ui.BtnLogOpenFolder.Add_Click({ $script:MspkiGui.Ui.BtnOpenFolder.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))) })
    $ui.BtnErrLog.Add_Click({ Select-MspkiGuiTab -Index 7 })
    $ui.BtnErrOptions.Add_Click({ $u = $script:MspkiGui.Ui; $u.ExpOptions.IsExpanded = $true; [void]$u.TxtTimeout.Focus(); $u.TxtTimeout.SelectAll() })
    $g.Window.Add_Activated({ try { Update-MspkiGuiReportButton } catch { $null = $_ } })
    $ui.BtnOpenReport.Add_Click({ Open-MspkiGuiReport })
    $ui.BtnOpenFolder.Add_Click({
        $s = $script:MspkiGui
        $p = $s.OutputRoot
        if ($null -ne $s.Data -and $s.Data.OutputFolder) { $p = [string]$s.Data.OutputFolder }
        elseif ($s.LastFolder) { $p = $s.LastFolder }
        Open-MspkiGuiPath -Path $p -What 'output folder'
    })

    # Options summary
    $ui.TxtTimeout.Add_TextChanged({ Update-MspkiGuiOptionsSummary })
    foreach ($n in @('ChkSkipNetwork', 'ChkProxy', 'ChkNdesAdmin', 'ChkIssued')) { $ui[$n].Add_Click({ Update-MspkiGuiOptionsSummary }) }

    # Findings: filters, grouping, selection, copy, export
    $ui.FltText.Add_TextChanged({ Update-MspkiGuiFilter })
    foreach ($n in @('FltSeverity', 'FltCategory', 'FltConfidence')) { $ui[$n].Add_SelectionChanged({ Update-MspkiGuiFilter }) }
    $ui.BtnClearFilters.Add_Click({ Clear-MspkiGuiFilter })
    foreach ($ev in 'Checked', 'Unchecked') { $ui.BtnFilters."Add_$ev"({ try { Update-MspkiGuiFindingsFilterMode } catch { $null = $_ } }) }
    $ui.FindPanel.Add_SizeChanged({ param($s, $e) if ($e.HeightChanged) { try { Update-MspkiGuiFindingsFilterMode } catch { $null = $_ } } })
    $ui.BtnExport.Add_Click({ Export-MspkiGuiFilteredView })
    $groupOn = {
        $s = $script:MspkiGui
        if ($null -eq $s.View) { return }
        $s.View.GroupDescriptions.Clear()
        if ([bool]$s.Ui.ChkGroup.IsChecked) { $s.View.GroupDescriptions.Add((New-Object System.Windows.Data.PropertyGroupDescription('Category'))) }
    }
    $ui.ChkGroup.Add_Click($groupOn)
    # GUI-7 W-16: a value that is shown with invisible break hints (so that it wraps after a comma, a dot or a slash) is copied without
    # them: Ctrl+C or "Copy" in a selectable value puts the plain text on the clipboard.
    [System.Windows.Input.CommandManager]::AddPreviewExecutedHandler($script:MspkiGui.Window,[System.Windows.Input.ExecutedRoutedEventHandler]{ param($sender, $e)
            if ($e.Command -ne [System.Windows.Input.ApplicationCommands]::Copy) { return }
            $tb = $e.OriginalSource
            if ($tb -isnot [System.Windows.Controls.TextBox]) { return }
            $sel = [string]$tb.SelectedText
            if (-not $sel) { return }
            $clean = Remove-MspkiGuiBreakHint -Text $sel
            if ($clean -ceq $sel) { return }
            [void](Set-MspkiGuiClipboard -Text $clean); $e.Handled = $true
        })
    $ui.FindingsGrid.Add_SelectionChanged({
        $row = $script:MspkiGui.Ui.FindingsGrid.SelectedItem
        if ($null -ne $row) { Show-MspkiGuiFindingPane -Finding $row.Finding } else { Show-MspkiGuiFindingPane -Finding $null }
    })
    $ui.FindingsGrid.Add_PreviewKeyDown({
        param($sender, $e)
        if ($e.Key -eq 'C' -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) {
            $t = Get-MspkiGuiSelectedRowsText
            if ($t) { [void](Set-MspkiGuiClipboard -Text $t) }
            $e.Handled = $true
        }
    })
    $ui.MenuCopyRows.Add_Click({ $t = Get-MspkiGuiSelectedRowsText; if ($t) { [void](Set-MspkiGuiClipboard -Text $t) } })
    $ui.MenuCopyMessage.Add_Click({ $r = $script:MspkiGui.Ui.FindingsGrid.SelectedItem; if ($null -ne $r) { [void](Set-MspkiGuiClipboard -Text ([string]$r.Finding.Message)) } })
    $ui.MenuCopyTarget.Add_Click({ $r = $script:MspkiGui.Ui.FindingsGrid.SelectedItem; if ($null -ne $r) { [void](Set-MspkiGuiClipboard -Text ([string]$r.Finding.Target)) } })
    $ui.MenuCopyDetails.Add_Click({ $r = $script:MspkiGui.Ui.FindingsGrid.SelectedItem; if ($null -ne $r) { [void](Set-MspkiGuiClipboard -Text (Get-MspkiGuiFindingDetail -Finding $r.Finding).CopyText) } })
    # A right-click selects the row under the pointer first, so that "Copy" acts on what the user pointed at.
    $ui.FindingsGrid.Add_PreviewMouseRightButtonDown({
        param($sender, $e)
        $d = $e.OriginalSource -as [System.Windows.DependencyObject]
        while ($null -ne $d -and $d -isnot [System.Windows.Controls.DataGridRow]) { $d = [System.Windows.Media.VisualTreeHelper]::GetParent($d) }
        if ($null -ne $d -and -not $d.IsSelected) { $sender.SelectedItems.Clear(); $d.IsSelected = $true }
    })

    # Summary: tiles and top issues are buttons; one handler per list
    $btnClick = [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent
    $tagOf = {
        param($e)
        $b = $e.OriginalSource -as [System.Windows.Controls.Primitives.ButtonBase]
        if ($null -eq $b) { $b = $e.Source -as [System.Windows.Controls.Primitives.ButtonBase] }
        if ($null -eq $b) { return '' }
        $script:MspkiGui.LastClicked = $b
        return [string]$b.Tag
    }
    $tileHandler = [System.Windows.RoutedEventHandler]{ param($s, $e) $t = (& $script:MspkiGuiTagOf $e); if ($t) { Show-MspkiGuiFilteredStatus -Value $t } }
    $script:MspkiGuiTagOf = $tagOf
    $ui.TileList.AddHandler($btnClick, $tileHandler)
    $ui.SevTileList.AddHandler($btnClick, $tileHandler)

    # Overview: KPI tiles open the Objects page for their type, CA cards open the CA object
    $ui.KpiList.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) $t = (& $script:MspkiGuiTagOf $e); if ($t -and $t.StartsWith('type:')) { Show-MspkiGuiObjectsOfType -Type $t.Substring(5) } })
    $ui.CaList.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) $t = (& $script:MspkiGuiTagOf $e); if ($t -and $t.StartsWith('ent:')) { Show-MspkiGuiObject -Id $t.Substring(4) } })
    # Mission control: actions open their finding (causes and checks), area bars filter the Findings page, the map redraws on resize.
    $ui.ActionList.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) $t = (& $script:MspkiGuiTagOf $e); if ($t) { Show-MspkiGuiFinding -Id $t -ToCauses } })
    $ui.CoverageList.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) $t = (& $script:MspkiGuiTagOf $e); if ($t) { Show-MspkiGuiFinding -Id $t } })
    $ui.AreaPanel.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) Show-MspkiGuiArea -Tag (& $script:MspkiGuiTagOf $e) })
    $ui.BtnAllActions.Add_Click({ Switch-MspkiGuiActionList })
    $ui.BtnScoreRing.Add_Click({ Show-MspkiGuiAllActions })
    $ui.BtnScoreHow.Add_Click({ $sc = $script:MspkiGui.Score; $p = $script:MspkiGui.Ui.PopScore; if ($p.IsOpen) { $p.IsOpen = $false } elseif ($null -ne $sc) { $script:MspkiGui.Ui.TxtScoreHow.Text = $sc.HowText; $p.IsOpen = $true } })
    $ui.BtnReplay.Add_Click({ Start-MspkiGuiMissionAnimation })
    $ui.FindingsGrid.Add_SizeChanged({ try { Update-MspkiGuiGridColumns } catch { [void](Invoke-MspkiGuiUnhandledError -Exception $_.Exception -Source 'grid') } })
    # GUI-9: every table keeps the column widths it is set to after the window was made smaller (Restore-MspkiGuiGridWidth).
    Register-MspkiGuiGridWidthGuard -Grids @($ui.FindingsGrid, $ui.PkiGrid, $ui.PkiIssuedGrid, $ui.PkiAddrGrid, $ui.QrGrid)
    # D-06: the map pane opens and closes with what it shows (a property change of the host, no polling).
    $script:MspkiGuiMapPaneWatch = [System.EventHandler]{ try { Update-MspkiGuiMapPaneSpace } catch { $null = $_ } }
    [System.ComponentModel.DependencyPropertyDescriptor]::FromProperty([System.Windows.Controls.ContentControl]::ContentProperty, [System.Windows.Controls.ContentControl]).AddValueChanged($ui.MapHost, $script:MspkiGuiMapPaneWatch)
    Update-MspkiGuiMapPaneSpace
    # GX9: the Learn page, Explain mode and the tour (settings in outgui-settings.json).
    Initialize-MspkiGuiLearn
    $ui.MapCanvasHost.Add_SizeChanged({ try { Invoke-MspkiGuiMapDraw } catch { [void](Invoke-MspkiGuiUnhandledError -Exception $_.Exception -Source 'map') } })

    # Details panes (Findings, Discovery map, Objects): Copy, Back, related objects, breadcrumbs, findings. One handler each.
    $ui.FindingHost.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) Invoke-MspkiGuiPaneCommand -HostName 'FindingHost' -Tag (& $script:MspkiGuiTagOf $e) })
    $ui.MapHost.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) Invoke-MspkiGuiPaneCommand -HostName 'MapHost' -Tag (& $script:MspkiGuiTagOf $e) })
    $ui.ObjHost.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) Invoke-MspkiGuiPaneCommand -HostName 'ObjHost' -Tag (& $script:MspkiGuiTagOf $e) })
    $ui.TimelineHost.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) Invoke-MspkiGuiPaneCommand -HostName 'TimelineHost' -Tag (& $script:MspkiGuiTagOf $e) })
    $ui.SvcHost.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) Invoke-MspkiGuiPaneCommand -HostName 'SvcHost' -Tag (& $script:MspkiGuiTagOf $e) })
    # PKI services page: a service opens its object, a finding opens the finding (both in the pane on the right)
    $ui.SvcList.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) Open-MspkiGuiServiceItem -Tag (& $script:MspkiGuiTagOf $e) })
    # GUI-2 C2: the second column of service cards, and the choice between one column and two as the list's width changes.
    $ui.SvcList2.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) Open-MspkiGuiServiceItem -Tag (& $script:MspkiGuiTagOf $e) })
    $ui.SvcScroll.Add_SizeChanged({ try { Set-MspkiGuiServiceColumn } catch { $null = $_ } })

    # Discovery Map: selection, expand/collapse
    $ui.MapTree.Add_SelectedItemChanged({ if (-not $script:MspkiGui.TreeSyncing) { Show-MspkiGuiNodePane -Node $script:MspkiGui.Ui.MapTree.SelectedItem } })
    Initialize-MspkiGuiMapPage
    Initialize-MspkiGuiTimelinePage
    Initialize-MspkiGuiHistoryPage
    Initialize-MspkiGuiPkiPage
    Initialize-MspkiGuiFixPage
    Initialize-MspkiGuiCertsPage
    Initialize-MspkiGuiQuantumPage
    Initialize-MspkiGuiMigrationPage

    # Navigation (GUI-1): an item names its page (Tag), so the order of the pane is free of the fixed page indexes. Tooltips carry the
    # shortcut of the item's place, from the one page table.
    $pageByTab = @{}; foreach ($p in (Get-MspkiGuiPageList)) { $pageByTab[$p.Tab] = $p }
    foreach ($it in $ui.NavList.Items) { $p = $pageByTab[[string]$it.Tag]; if ($null -ne $p) { $it.ToolTip = $(if ($p.Shortcut) { '{0} ({1})' -f $p.Title, $p.Shortcut } else { $p.Title }) } }
    $ui.NavList.SelectedIndex = 0
    # GUI-7 W-30 (VERIFY-1 V1-29; WCAG 2.2, 3.2.1 On Focus): the page list uses manual activation. A WPF list selects the item the
    # keyboard focus moves to (Tab from the list, the arrow keys); that selection is taken back, so moving the focus never changes the
    # page. Enter or Space on the focused item, a click, a shortcut, or a selection made by code or an assistive tool opens the page.
    # The tunnelling event sets the mark before the list's own handler selects; the bubbling one (and the next idle moment) clears it.
    $ui.NavList.Add_PreviewGotKeyboardFocus({
        $script:MspkiGui.NavFocusMove = $true
        [void]$script:MspkiGui.Ui.NavList.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Input, [System.Action]{ $script:MspkiGui.NavFocusMove = $false })
    })
    $ui.NavList.AddHandler([System.Windows.Input.Keyboard]::GotKeyboardFocusEvent, [System.Windows.Input.KeyboardFocusChangedEventHandler]{ $script:MspkiGui.NavFocusMove = $false }, $true)
    $ui.NavList.Add_PreviewKeyDown({
        param($sender, $e)
        $it = [System.Windows.Input.Keyboard]::FocusedElement
        if ($it -isnot [System.Windows.Controls.ListBoxItem] -or -not $sender.Items.Contains($it)) { return }
        $k = [string]$e.Key
        if ($k -eq 'Return') { $sender.SelectedItem = $it; $e.Handled = $true; return }
        # The arrow keys are moved here: the list's own key handling selects after it has moved the focus.
        if (@('Up', 'Down', 'Home', 'End', 'PageUp', 'PageDown', 'Left', 'Right') -notcontains $k) { return }
        if ([System.Windows.Input.Keyboard]::Modifiers -ne [System.Windows.Input.ModifierKeys]::None) { return }
        $e.Handled = $true
        $rows = @($sender.Items | Where-Object { $_.IsEnabled -and $_.IsVisible })
        $at = [array]::IndexOf($rows, $it)
        $to = $at
        switch ($k) { 'Up' { $to = $at - 1 } 'Down' { $to = $at + 1 } { $_ -eq 'Home' -or $_ -eq 'PageUp' } { $to = 0 } { $_ -eq 'End' -or $_ -eq 'PageDown' } { $to = $rows.Count - 1 } }
        $to = [math]::Max(0, [math]::Min($rows.Count - 1, $to))
        if ($to -ne $at -and $to -ge 0) { [void][System.Windows.Input.Keyboard]::Focus($rows[$to]) }
    })
    $ui.NavList.Add_SelectionChanged({
        $u = $script:MspkiGui.Ui
        $it = $u.NavList.SelectedItem
        if ([bool]$script:MspkiGui.NavFocusMove) {
            $onShow = ''; if ($null -ne $u.Tabs.SelectedItem) { $onShow = [string]$u.Tabs.SelectedItem.Name }
            if ($null -eq $it -or [string]$it.Tag -ne $onShow) {
                foreach ($x in $u.NavList.Items) { if ([string]$x.Tag -eq $onShow) { $u.NavList.SelectedItem = $x; break } }
                return
            }
        }
        if ($null -eq $it -or -not [string]$it.Tag) { return }
        $tab = $u[[string]$it.Tag]
        if ($null -ne $tab -and $u.Tabs.SelectedItem -ne $tab) { $u.Tabs.SelectedItem = $tab }
    })

    # Objects page: search, type filter, needs-attention switch, selection
    $ui.FltObj.Add_TextChanged({ Update-MspkiGuiObjectFilter })
    $ui.FltObjType.Add_SelectionChanged({ Update-MspkiGuiObjectFilter })
    $ui.ChkObjAttention.Add_Click({ Update-MspkiGuiObjectFilter })
    $ui.BtnObjClear.Add_Click({ Clear-MspkiGuiObjectFilter })
    $ui.ObjList.Add_SelectionChanged({
        $s = $script:MspkiGui
        $row = $s.Ui.ObjList.SelectedItem
        if ($null -eq $row) { return }
        Reset-MspkiGuiPaneNav -HostName 'ObjHost'
        $s.Nav.ObjHost.Trail = [string[]]@([string]$row.Id)
        Show-MspkiGuiEntityPane -HostName 'ObjHost'
    })
    $ui.BtnExpandAll.Add_Click({ $t = $script:MspkiGui.Ui.MapTree; Set-MspkiGuiTreeExpansion -Parent $t -Expand $true })
    $ui.BtnCollapseAll.Add_Click({ $t = $script:MspkiGui.Ui.MapTree; Set-MspkiGuiTreeExpansion -Parent $t -Expand $false })

    # Run Log (opening the tab scrolls to the newest line when auto-scroll is on)
    $ui.Tabs.Add_SelectionChanged({
        param($sender, $e)
        if ($e.OriginalSource -ne $sender) { return }
        $u = $script:MspkiGui.Ui
        # D-28: on the Overview the live ring and stage line show the progress; the thin top bar is for the other pages.
        $u.Progress.Opacity = $(if ($u.Tabs.SelectedItem -eq $u.TabSummary) { 0.0 } else { 1.0 })
        # The navigation pane follows the page (a shortcut, the palette or a link changed it).
        $tabName = ''; if ($null -ne $u.Tabs.SelectedItem) { $tabName = [string]$u.Tabs.SelectedItem.Name }
        foreach ($it in $u.NavList.Items) { if ([string]$it.Tag -eq $tabName) { if ($u.NavList.SelectedItem -ne $it) { $u.NavList.SelectedItem = $it }; break } }
        if ($u.Tabs.SelectedItem -eq $u.TabPki) { try { Set-MspkiGuiPkiView } catch { $null = $_ } }
        Request-MspkiGuiExplainUpdate
        if ($u.Tabs.SelectedItem -eq $u.TabHistory) { Update-MspkiGuiHistoryPage }
        if ($u.Tabs.SelectedItem -eq $u.TabQuantum) { try { Update-MspkiGuiQuantumPage } catch { $null = $_ } }
        if ($u.Tabs.SelectedItem -eq $u.TabMigration) { try { Update-MspkiGuiMigrationPage } catch { $null = $_ } }
        if ($u.Tabs.SelectedItem -eq $u.TabLog) {
            [void]$u.LogList.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action]{ Update-MspkiGuiLogView -Scroll })
        }
    })
    $ui.FltLog.Add_TextChanged({ Update-MspkiGuiLogView })
    $ui.FltLogLevel.Add_SelectionChanged({ Update-MspkiGuiLogView })
    $ui.ChkFollow.Add_Click({ if ([bool]$script:MspkiGui.Ui.ChkFollow.IsChecked) { Update-MspkiGuiLogView -Scroll } })
    $ui.BtnCopyLog.Add_Click({
        $lines = @($script:MspkiGui.Ui.LogList.Items | ForEach-Object { $_.Text })
        if ($lines.Count -gt 0) { [void](Set-MspkiGuiClipboard -Text ($lines -join "`r`n")) }
    })

    # Keyboard: every shortcut is in Invoke-MspkiGuiShortcut (GX4). Alt+key arrives as Key=System with the real key in SystemKey.
    $g.Window.Add_PreviewKeyDown({
        param($sender, $e)
        $m = [System.Windows.Input.Keyboard]::Modifiers
        $k = $e.Key
        if ($k -eq [System.Windows.Input.Key]::System) { $k = $e.SystemKey }
        $ctrl = ($m -band [System.Windows.Input.ModifierKeys]::Control) -ne 0
        $alt = ($m -band [System.Windows.Input.ModifierKeys]::Alt) -ne 0
        $shift = ($m -band [System.Windows.Input.ModifierKeys]::Shift) -ne 0
        if (Invoke-MspkiGuiShortcut -Key ([string]$k) -Ctrl $ctrl -Alt $alt -Shift $shift) { $e.Handled = $true }
    })

    # Command palette: search as the user types (debounced when the run is large), a click on the dimmed window closes it, a click on a result opens it.
    $g.PaletteTimer = New-Object System.Windows.Threading.DispatcherTimer
    $g.PaletteTimer.Interval = [TimeSpan]::FromMilliseconds(70)
    $g.PaletteTimer.Add_Tick({ $script:MspkiGui.PaletteTimer.Stop(); Update-MspkiGuiPalette })
    $ui.PaletteText.Add_TextChanged({
        $s = $script:MspkiGui
        if ($s.PaletteSilent -or $s.Ui.PaletteLayer.Visibility -ne 'Visible') { return }
        if (@($s.PaletteItems).Count -gt 1500) { $s.PaletteTimer.Stop(); $s.PaletteTimer.Start() } else { Update-MspkiGuiPalette }
    })
    $ui.PaletteScrim.Add_MouseLeftButtonDown({ Close-MspkiGuiPalette })
    $ui.PaletteList.Add_PreviewMouseLeftButtonUp({
        param($sender, $e)
        $src = $e.OriginalSource -as [System.Windows.DependencyObject]
        while ($null -ne $src -and $src -isnot [System.Windows.Controls.ListBoxItem]) { $src = [System.Windows.Media.VisualTreeHelper]::GetParent($src) }
        if ($null -ne $src) { Invoke-MspkiGuiPaletteAction -Action ([string]$src.DataContext.Action); $e.Handled = $true }
    })

    # B-7 / B-8: the score explanation stays open under the window's control (no mouse capture, so a system close is never swallowed): a
    # click anywhere in the window, leaving the window, moving it or closing it closes the explanation.
    $g.Window.Add_PreviewMouseDown({ [void](Close-MspkiGuiPopup -NotUnderMouse) })
    $g.Window.Add_Deactivated({ [void](Close-MspkiGuiPopup) })
    $g.Window.Add_LocationChanged({ [void](Close-MspkiGuiPopup) })
    $g.Window.Add_Closing({ [void](Close-MspkiGuiPopup) })

    $g.Window.Add_Closing({
        param($sender, $e)
        $s = $script:MspkiGui
        if ($null -eq $s.Run) { return }
        if ($s.CloseRequested) {
            # Second attempt while waiting: stop the engine now and let the window close.
            Stop-MspkiGuiRunspace -Run $s.Run
            $s.Run = $null
            $s.Timer.Stop()
            return
        }
        $e.Cancel = $true
        $s.CloseRequested = $true
        Request-MspkiGuiCancel
        Set-MspkiGuiState -Text 'Cancelling the run before closing... the window closes by itself in a few seconds.' -State Warn
    })
    $g.Window.Add_Closed({
        $s = $script:MspkiGui
        if ($null -ne $s.ThemeTimer) { $s.ThemeTimer.Stop() }
        # GUI-7 Priority 3a: a 'Check again' that is still going is ended with the window (leave nothing running).
        try { Stop-MspkiGuiWatchCheck } catch { $null = $_ }
        Stop-MspkiGuiMapWorker
        if ($null -ne $s.Timer) { $s.Timer.Stop() }
        foreach ($t in @($s.PaletteTimer, $s.MapTimer, $s.MapSearchTimer)) { if ($null -ne $t) { try { $t.Stop() } catch { $null = $_ } } }
        # Memory check (2026-11-29): AddValueChanged is held by a static WPF table; without this the closed window, its handlers and the
        # results it showed stay in memory for the life of the process (each window test kept about 22 MB).
        Unregister-MspkiGuiCrashGuard
        try { [System.ComponentModel.DependencyPropertyDescriptor]::FromProperty([System.Windows.Controls.ContentControl]::ContentProperty, [System.Windows.Controls.ContentControl]).RemoveValueChanged($s.Ui.MapHost, $script:MspkiGuiMapPaneWatch) } catch { $null = $_ }
    })

    if ($OpenResults) { Open-MspkiGuiResultsFile -Path $OpenResults }
    return $g.Window
}
