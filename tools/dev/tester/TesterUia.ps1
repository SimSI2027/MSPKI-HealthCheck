# Developer-only test harness (test round 0, automated tester). Never shipped, never referenced by src\ or the entry scripts.
# Drives the REAL MSPKI Health Check window from outside its process with the in-box UI Automation client, the way a person would:
# it finds controls by their accessible names, invokes them, sends keys, reads the texts on screen and captures screenshots.
# Every check is recorded with its evidence (screenshot path and the text read from the window). Read-only towards everything except
# the evidence folder it is given (which must be under out\).
# Needs Windows PowerShell 5.1 started with -STA (clipboard). Dot-source it, then call Initialize-TesterSession.

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:TesterState = [pscustomobject]@{
    Repo        = ''
    Evidence    = ''
    RunsRoot    = ''
    Step        = ''
    Process     = $null
    Window      = $null
    Checks      = New-Object System.Collections.ArrayList
    Timings     = New-Object System.Collections.ArrayList
    A11y        = New-Object System.Collections.ArrayList
    ShotCount   = 0
    LogPath     = ''
    Shown       = ''
    LiveResults = ''   # results.json of a check run live in the window (step LIVE); only a live run offers fix scripts (D28)
}

$script:AE = [System.Windows.Automation.AutomationElement]
$script:TS = [System.Windows.Automation.TreeScope]
$script:CT = [System.Windows.Automation.ControlType]

function Initialize-TesterSession {
    param([Parameter(Mandatory = $true)][string]$Repo, [Parameter(Mandatory = $true)][string]$Evidence, [string]$RunsRoot = '')
    $full = [System.IO.Path]::GetFullPath($Evidence)
    $outRoot = [System.IO.Path]::GetFullPath((Join-Path $Repo 'out')) + '\'
    if (-not $full.StartsWith($outRoot, [StringComparison]::OrdinalIgnoreCase)) { throw "Evidence folder must be under $outRoot" }
    $script:TesterState.Repo = $Repo
    $script:TesterState.Evidence = $full
    $script:TesterState.RunsRoot = $(if ($RunsRoot) { [System.IO.Path]::GetFullPath($RunsRoot) } else { Join-Path $full 'runs' })
    foreach ($d in @($full, (Join-Path $full 'shots'), $script:TesterState.RunsRoot)) { [void][System.IO.Directory]::CreateDirectory($d) }
    $script:TesterState.LogPath = Join-Path $full 'step-log.txt'
}

function Write-TesterLog {
    param([string]$Text)
    $line = '{0:HH:mm:ss.fff} [{1}] {2}' -f (Get-Date), $script:TesterState.Step, $Text
    Add-Content -LiteralPath $script:TesterState.LogPath -Value $line -Encoding UTF8
    Write-Host $line
}

function Set-TesterStep { param([string]$Step) $script:TesterState.Step = $Step; Write-TesterLog "---- step $Step ----" }

# ---------------------------------------------------------------- window and process

function Start-TesterApp {
    <# Starts the window as a person would (new Windows PowerShell 5.1, STA, normal user) and waits for it. Returns the window element. #>
    param([string]$Theme = 'Auto', [string]$OpenResults = '', [int]$TimeoutSec = 90)
    $entry = Join-Path $script:TesterState.Repo 'Start-MspkiHealthCheckGui.ps1'
    $argList = @('-NoProfile', '-STA', '-File', ('"{0}"' -f $entry), '-OutputPath', ('"{0}"' -f $script:TesterState.RunsRoot))
    if ($Theme -ne 'Auto') { $argList += @('-Theme', $Theme) }
    if ($OpenResults) { $argList += @('-OpenResults', ('"{0}"' -f $OpenResults)) }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $p = Start-Process -FilePath "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList $argList -PassThru -WorkingDirectory $script:TesterState.Repo
    $script:TesterState.Process = $p
    $script:TesterState.Shown = $(if ($OpenResults) { [System.IO.Path]::GetFullPath($OpenResults) } else { '' })
    $win = $null
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec -and -not $win) {
        Start-Sleep -Milliseconds 250
        $cond = New-Object System.Windows.Automation.AndCondition(
            (New-Object System.Windows.Automation.PropertyCondition($script:AE::ProcessIdProperty, $p.Id)),
            (New-Object System.Windows.Automation.PropertyCondition($script:AE::ControlTypeProperty, $script:CT::Window)))
        $win = $script:AE::RootElement.FindFirst($script:TS::Children, $cond)
        if ($p.HasExited) { break }
    }
    if (-not $win) { throw "Window did not appear within $TimeoutSec s (process exited: $($p.HasExited))" }
    # The window is up; wait until its Overview content is there (the startup work finishes on the dispatcher).
    [void](Wait-TesterElement -Name 'Overview' -TimeoutSec 30 -Root $win)
    $script:TesterState.Window = $win
    Add-TesterTiming -What 'Window start (process start to Overview shown)' -Ms $sw.ElapsedMilliseconds
    Write-TesterLog ("Window up: pid {0}, title '{1}', {2} ms" -f $p.Id, $win.Current.Name, $sw.ElapsedMilliseconds)
    Set-TesterForeground
    return $win
}

function Set-TesterForeground {
    try { $wp = $script:TesterState.Window.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern); if ($wp.Current.WindowVisualState -eq 'Minimized') { $wp.SetWindowVisualState('Normal') } } catch { }
    try { $script:TesterState.Window.SetFocus() } catch { Write-TesterLog "SetFocus on window failed: $($_.Exception.Message)" }
    Start-Sleep -Milliseconds 150
}

function Stop-TesterApp {
    <# Closes the window with its own close command (like the X) and waits for the process to end. Returns the ms it took. #>
    param([int]$TimeoutSec = 60)
    $p = $script:TesterState.Process
    if (-not $p -or $p.HasExited) { return 0 }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try { $wp = $script:TesterState.Window.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern); $wp.Close() } catch { Write-TesterLog "WindowPattern.Close failed: $($_.Exception.Message)" }
    if (-not $p.WaitForExit(10000)) {
        # Seen in test round 0 (defect): with a pop-up open the window ignores the system close request. Do what a person does: the X.
        Write-TesterLog 'Window ignored the close request for 10 s; pressing Esc and the title bar Close button (X)'
        [void](Save-TesterShot -Label 'close-ignored')
        try { Send-TesterKeys '{ESC}' -AfterMs 300 } catch { }
        try { $x = Find-TesterElement -Name 'Close' -Type Button; if ($x) { [void](Invoke-TesterElement $x) } } catch { }
    }
    if (-not $p.WaitForExit($TimeoutSec * 1000)) {
        Write-TesterLog "Window did not close within $TimeoutSec s; ending the test process"
        try { $p.Kill() } catch { }
        return -1
    }
    return $sw.ElapsedMilliseconds
}

# ---------------------------------------------------------------- finding elements (accessible names first)

function Get-TesterRoot { param($Root) if ($Root) { return $Root } return $script:TesterState.Window }

function Find-TesterElement {
    <# Finds the first element with this accessible name (exact, or -Like pattern). Optional control type. $null when not found. #>
    param([string]$Name, [string]$Like = '', $Root, [string]$Type = '', [switch]$EnabledOnly)
    $r = Get-TesterRoot $Root
    if ($Like) {
        $all = $r.FindAll($script:TS::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
        foreach ($e in $all) {
            try {
                $n = $e.Current.Name
                if ($n -like $Like -and (-not $Type -or $e.Current.ControlType.ProgrammaticName -eq "ControlType.$Type") -and (-not $EnabledOnly -or $e.Current.IsEnabled)) { return $e }
            } catch { }
        }
        return $null
    }
    $c = New-Object System.Windows.Automation.PropertyCondition($script:AE::NameProperty, $Name)
    if ($Type) {
        $c = New-Object System.Windows.Automation.AndCondition($c, (New-Object System.Windows.Automation.PropertyCondition($script:AE::ControlTypeProperty, ($script:CT::$Type))))
    }
    if ($EnabledOnly) {
        $c = New-Object System.Windows.Automation.AndCondition($c, (New-Object System.Windows.Automation.PropertyCondition($script:AE::IsEnabledProperty, $true)))
    }
    return $r.FindFirst($script:TS::Descendants, $c)
}

function Find-TesterAll {
    param([string]$Name = '', [string]$Like = '', $Root, [string]$Type = '')
    $r = Get-TesterRoot $Root
    $cond = [System.Windows.Automation.Condition]::TrueCondition
    if ($Type) { $cond = New-Object System.Windows.Automation.PropertyCondition($script:AE::ControlTypeProperty, ($script:CT::$Type)) }
    $out = @()
    foreach ($e in $r.FindAll($script:TS::Descendants, $cond)) {
        try {
            $n = $e.Current.Name
            if ($Name -and $n -ne $Name) { continue }
            if ($Like -and $n -notlike $Like) { continue }
            $out += $e
        } catch { }
    }
    return $out
}

function Find-TesterById {
    param([string]$Id, $Root)
    $r = Get-TesterRoot $Root
    return $r.FindFirst($script:TS::Descendants, (New-Object System.Windows.Automation.PropertyCondition($script:AE::AutomationIdProperty, $Id)))
}

function Wait-TesterElement {
    param([string]$Name = '', [string]$Like = '', $Root, [string]$Type = '', [double]$TimeoutSec = 10, [switch]$EnabledOnly)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    do {
        $e = $null
        try { $e = Find-TesterElement -Name $Name -Like $Like -Root $Root -Type $Type -EnabledOnly:$EnabledOnly } catch { }
        if ($e) { return $e }
        Start-Sleep -Milliseconds 150
    } while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec)
    return $null
}

function Get-TesterControl {
    <# The control a person would use, found by its accessible NAME. A control the harness cannot find by a clear name is recorded as an
       accessibility finding; -FallbackId then tries the developer's AutomationId so the scenario can go on. #>
    param([Parameter(Mandatory = $true)][string]$Name, [string]$Type = '', [string]$FallbackId = '', [double]$TimeoutSec = 5, $Root, [switch]$EnabledOnly)
    $e = Wait-TesterElement -Name $Name -Type $Type -TimeoutSec $TimeoutSec -Root $Root -EnabledOnly:$EnabledOnly
    if ($e) { [void]$script:TesterState.A11y.Add([pscustomobject]@{ Step = $script:TesterState.Step; Name = $Name; Found = 'by name'; Note = '' }); return $e }
    if ($FallbackId) {
        $e = Find-TesterById -Id $FallbackId -Root $Root
        if ($e) {
            $n = ''; try { $n = $e.Current.Name } catch { }
            [void]$script:TesterState.A11y.Add([pscustomobject]@{ Step = $script:TesterState.Step; Name = $Name; Found = 'only by AutomationId'; Note = "id $FallbackId has name '$n'" })
            Write-TesterLog "A11Y: '$Name' not found by name; found by id $FallbackId (name '$n')"
            return $e
        }
    }
    [void]$script:TesterState.A11y.Add([pscustomobject]@{ Step = $script:TesterState.Step; Name = $Name; Found = 'not found'; Note = '' })
    Write-TesterLog "A11Y: '$Name' not found"
    return $null
}

# ---------------------------------------------------------------- acting

function Invoke-TesterElement {
    <# Presses a control: Invoke, else Toggle, else Select, else ExpandCollapse. Returns the pattern used, '' when none. #>
    param($Element)
    if (-not $Element) { return '' }
    $pats = $Element.GetSupportedPatterns()
    $ids = @($pats | ForEach-Object { $_.ProgrammaticName })
    try {
        if ($ids -contains 'InvokePatternIdentifiers.Pattern') { $Element.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); return 'Invoke' }
        if ($ids -contains 'TogglePatternIdentifiers.Pattern') { $Element.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern).Toggle(); return 'Toggle' }
        if ($ids -contains 'SelectionItemPatternIdentifiers.Pattern') { $Element.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select(); return 'Select' }
        if ($ids -contains 'ExpandCollapsePatternIdentifiers.Pattern') { $Element.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern).Expand(); return 'Expand' }
    } catch { Write-TesterLog "Invoke failed on '$($Element.Current.Name)': $($_.Exception.Message)"; return '' }
    return ''
}

function Invoke-TesterByName {
    param([Parameter(Mandatory = $true)][string]$Name, [string]$Type = '', [string]$FallbackId = '', [double]$TimeoutSec = 5, $Root)
    $e = Get-TesterControl -Name $Name -Type $Type -FallbackId $FallbackId -TimeoutSec $TimeoutSec -Root $Root -EnabledOnly
    if (-not $e) { $e = Get-TesterControl -Name $Name -Type $Type -FallbackId $FallbackId -TimeoutSec 1 -Root $Root }
    $how = Invoke-TesterElement $e
    Write-TesterLog ("Pressed '{0}' ({1})" -f $Name, $(if ($how) { $how } else { 'NOT PRESSED' }))
    return [bool]$how
}

function Get-TesterToggle {
    param($Element)
    try { return [string]$Element.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern).Current.ToggleState } catch { return '' }
}

function Set-TesterValue {
    param($Element, [string]$Value)
    try { $Element.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue($Value); return $true } catch { Write-TesterLog "SetValue failed: $($_.Exception.Message)"; return $false }
}

function Get-TesterValue {
    param($Element)
    try { return [string]$Element.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value } catch { return '' }
}

function Send-TesterKeys {
    <# Sends keys to the window like a keyboard (SendKeys syntax: ^k = Ctrl+K, {F5}, %{LEFT} = Alt+Left, {ESC}, {TAB}).
       -KeepFocus leaves the focus where it is (for Tab/F6 sequences); otherwise the window is activated first. #>
    param([Parameter(Mandatory = $true)][string]$Keys, [switch]$KeepFocus, [int]$AfterMs = 250)
    if (-not $KeepFocus) { Set-TesterForeground }
    else {
        $fg = $null; try { $fg = $script:AE::FocusedElement } catch { }
        if (-not $fg -or $fg.Current.ProcessId -ne $script:TesterState.Process.Id) { Write-TesterLog 'Focus had left the window; activating it again'; Set-TesterForeground }
    }
    [System.Windows.Forms.SendKeys]::SendWait($Keys)
    Start-Sleep -Milliseconds $AfterMs
}

function Get-TesterFocusName {
    try { $f = $script:AE::FocusedElement; return ('{0} | {1} | {2}' -f $f.Current.ControlType.ProgrammaticName.Replace('ControlType.', ''), $f.Current.Name, $f.Current.AutomationId) } catch { return '(unknown)' }
}

# ---------------------------------------------------------------- reading what is on screen

function Get-TesterTexts {
    <# The text a person sees under Root: names of text, button, hyperlink, list item and similar elements, in tree order, de-duplicated
       on neighbours. Offscreen elements are left out unless -IncludeOffscreen. #>
    param($Root, [switch]$IncludeOffscreen, [int]$Max = 4000)
    $r = Get-TesterRoot $Root
    $list = New-Object System.Collections.Generic.List[string]
    $last = ''
    foreach ($e in $r.FindAll($script:TS::Descendants, [System.Windows.Automation.Condition]::TrueCondition)) {
        try {
            $c = $e.Current
            if (-not $IncludeOffscreen -and $c.IsOffscreen) { continue }
            $n = [string]$c.Name
            if (-not $n -or $n -eq $last) { continue }
            $list.Add($n); $last = $n
            if ($list.Count -ge $Max) { break }
        } catch { }
    }
    return , $list.ToArray()
}

function Get-TesterTextBlob { param($Root, [switch]$IncludeOffscreen) return ((Get-TesterTexts -Root $Root -IncludeOffscreen:$IncludeOffscreen) -join "`n") }

function Save-TesterTree {
    <# Writes the UI Automation tree (type, name, id, enabled, offscreen) to a text file in the evidence folder. #>
    param([string]$Label, $Root, [int]$MaxDepth = 40)
    $r = Get-TesterRoot $Root
    $sb = New-Object System.Text.StringBuilder
    $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
    $stack = New-Object System.Collections.Stack
    $stack.Push(@($r, 0))
    $count = 0
    while ($stack.Count -gt 0 -and $count -lt 20000) {
        $item = $stack.Pop(); $e = $item[0]; $d = $item[1]
        try {
            $c = $e.Current
            [void]$sb.AppendLine(('{0}{1} "{2}" id={3}{4}{5}' -f (' ' * ($d * 2)), $c.ControlType.ProgrammaticName.Replace('ControlType.', ''), $c.Name, $c.AutomationId,
                    $(if (-not $c.IsEnabled) { ' [disabled]' } else { '' }), $(if ($c.IsOffscreen) { ' [offscreen]' } else { '' })))
        } catch { continue }
        $count++
        if ($d -ge $MaxDepth) { continue }
        $kids = @(); $k = $walker.GetFirstChild($e)
        while ($k) { $kids += $k; $k = $walker.GetNextSibling($k) }
        for ($i = $kids.Count - 1; $i -ge 0; $i--) { $stack.Push(@($kids[$i], ($d + 1))) }
    }
    $path = Join-Path $script:TesterState.Evidence ('tree-{0}.txt' -f $Label)
    [System.IO.File]::WriteAllText($path, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
    return $path
}

function Save-TesterShot {
    <# Screenshot of the window as it is on screen (what a person sees). Returns the file name. #>
    param([string]$Label, $Element)
    $e = $(if ($Element) { $Element } else { $script:TesterState.Window })
    $script:TesterState.ShotCount++
    $name = '{0:000}-{1}-{2}.png' -f $script:TesterState.ShotCount, ($script:TesterState.Step -replace '[^\w\.-]', '_'), ($Label -replace '[^\w\.-]', '_')
    $path = Join-Path (Join-Path $script:TesterState.Evidence 'shots') $name
    try {
        $rect = $e.Current.BoundingRectangle
        $w = [int][Math]::Ceiling($rect.Width); $h = [int][Math]::Ceiling($rect.Height)
        if ($w -le 0 -or $h -le 0) { throw 'empty rectangle' }
        $bmp = New-Object System.Drawing.Bitmap($w, $h)
        $gr = [System.Drawing.Graphics]::FromImage($bmp)
        $gr.CopyFromScreen([int]$rect.X, [int]$rect.Y, 0, 0, (New-Object System.Drawing.Size($w, $h)))
        $gr.Dispose()
        $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
    } catch { Write-TesterLog "Screenshot failed: $($_.Exception.Message)"; return '' }
    return $name
}

function Get-TesterClipboard {
    for ($i = 0; $i -lt 5; $i++) { try { return [System.Windows.Forms.Clipboard]::GetText() } catch { Start-Sleep -Milliseconds 200 } }
    return ''
}
function Set-TesterClipboard { param([string]$Text) for ($i = 0; $i -lt 5; $i++) { try { [System.Windows.Forms.Clipboard]::SetText($Text); return } catch { Start-Sleep -Milliseconds 200 } } }

# ---------------------------------------------------------------- recording results

function Add-TesterCheck {
    <# One "You should see" / "Good means" statement: Pass, Fail or Human (needs a human), with evidence. #>
    param([Parameter(Mandatory = $true)][string]$Id, [Parameter(Mandatory = $true)][string]$Expect, [Parameter(Mandatory = $true)][ValidateSet('Pass', 'Fail', 'Human', 'Info')][string]$Result,
        [string]$Seen = '', [string]$Shot = '')
    if ($Shot -eq 'auto') { $Shot = Save-TesterShot -Label $Id }
    $o = [pscustomobject]@{ Step = $script:TesterState.Step; Id = $Id; Expect = $Expect; Result = $Result; Seen = ($Seen -replace '\s+', ' ').Trim(); Shot = $Shot; Time = (Get-Date).ToString('s') }
    [void]$script:TesterState.Checks.Add($o)
    Write-TesterLog ("CHECK {0} {1}: {2} | seen: {3}" -f $Result.ToUpper(), $Id, $Expect, $(if ($o.Seen.Length -gt 300) { $o.Seen.Substring(0, 300) + '...' } else { $o.Seen }))
}

function Add-TesterTiming { param([string]$What, [double]$Ms) [void]$script:TesterState.Timings.Add([pscustomobject]@{ Step = $script:TesterState.Step; What = $What; Ms = [int]$Ms }); Write-TesterLog ("TIMING {0}: {1} ms" -f $What, [int]$Ms) }

function Save-TesterResults {
    <# Appends this scenario's checks, timings and accessibility notes to the CSV files of the evidence pack. #>
    param([string]$Scenario)
    $ev = $script:TesterState.Evidence
    $script:TesterState.Checks | Select-Object @{n = 'Scenario'; e = { $Scenario } }, * | Export-Csv -LiteralPath (Join-Path $ev 'checks.csv') -NoTypeInformation -Append -Encoding UTF8
    $script:TesterState.Timings | Select-Object @{n = 'Scenario'; e = { $Scenario } }, * | Export-Csv -LiteralPath (Join-Path $ev 'timings.csv') -NoTypeInformation -Append -Encoding UTF8
    $script:TesterState.A11y | Select-Object @{n = 'Scenario'; e = { $Scenario } }, * | Export-Csv -LiteralPath (Join-Path $ev 'a11y.csv') -NoTypeInformation -Append -Encoding UTF8
    $script:TesterState.Checks.Clear(); $script:TesterState.Timings.Clear(); $script:TesterState.A11y.Clear()
}

# ---------------------------------------------------------------- run helpers

function Get-TesterRunFolders { return @(Get-ChildItem -LiteralPath $script:TesterState.RunsRoot -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d{8}-\d{6}' } | Sort-Object Name) }

function Test-TesterRunning {
    <# True while a run is going on: the Cancel button is enabled. #>
    $c = Find-TesterElement -Name 'Cancel the run'
    if (-not $c) { return $false }
    try { return [bool]$c.Current.IsEnabled } catch { return $false }
}

function Wait-TesterRunEnd {
    <# Waits until the run is over (Cancel off again). Samples the process memory. Returns @{ Ms; Finished; PeakMB }. #>
    param([int]$TimeoutSec = 900, [System.Diagnostics.Stopwatch]$Since)
    $sw = $(if ($Since) { $Since } else { [Diagnostics.Stopwatch]::StartNew() })
    $peak = 0; $lastLog = 0
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
        Start-Sleep -Milliseconds 500
        try { $script:TesterState.Process.Refresh(); $mb = [int]($script:TesterState.Process.PrivateMemorySize64 / 1MB); if ($mb -gt $peak) { $peak = $mb } } catch { }
        if (-not (Test-TesterRunning)) {
            Start-Sleep -Milliseconds 400
            if (-not (Test-TesterRunning)) { return [pscustomobject]@{ Ms = $sw.ElapsedMilliseconds; Finished = $true; PeakMB = $peak } }
        }
        if ($sw.Elapsed.TotalSeconds - $lastLog -ge 30) { $lastLog = $sw.Elapsed.TotalSeconds; Write-TesterLog ("  ... still running at {0:N0} s, private {1} MB" -f $sw.Elapsed.TotalSeconds, $peak) }
    }
    return [pscustomobject]@{ Ms = $sw.ElapsedMilliseconds; Finished = $false; PeakMB = $peak }
}

function Measure-TesterResponsive {
    <# The window answers UI Automation within the limit (a frozen dispatcher would not). Returns ms. #>
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try { [void]$script:TesterState.Window.Current.Name; [void](Find-TesterElement -Name 'Overview') } catch { }
    return $sw.ElapsedMilliseconds
}

function Show-TesterPage {
    <# Switches page with its keyboard shortcut and measures until the page's content is there (an element named -Ready appears). #>
    param([Parameter(Mandatory = $true)][int]$Number, [string]$Ready = '', [double]$TimeoutSec = 10)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Send-TesterKeys -Keys ('^{0}' -f $Number) -AfterMs 0
    $ok = $true
    if ($Ready) { $ok = [bool](Wait-TesterElement -Name $Ready -TimeoutSec $TimeoutSec) }
    $ms = $sw.ElapsedMilliseconds
    Add-TesterTiming -What ("Page switch Ctrl+{0}{1}" -f $Number, $(if ($Ready) { " (until '$Ready')" } else { '' })) -Ms $ms
    Start-Sleep -Milliseconds 300
    return $ok
}

function Get-TesterToasts {
    <# The notices at the bottom right (their texts), read from the toast host. #>
    # The toast host has no automation peer, so its texts are read from the screen (bottom-right corner).
    $s = Get-TesterScreenText -Label 'toasts'
    $r = $script:TesterState.Window.Current.BoundingRectangle
    return (@($s.Lines | Where-Object { $_.X -gt ($r.Width * 0.66) -and $_.Y -gt ($r.Height * 0.55) -and $_.Y -lt ($r.Height - 34) } | Sort-Object Y | ForEach-Object { $_.Text }) -join "`n")
}

function Find-TesterDialog {
    <# A top-level or owned window of the app's process other than the main window (message box, file dialog). #>
    param([double]$TimeoutSec = 5, [string]$Like = '*', [switch]$Any)
    # Without -Any only real dialogs count (Win32 dialog class #32770: message boxes and the file dialog), not tool tips or pop-ups.
    $sw = [Diagnostics.Stopwatch]::StartNew()
    do {
        $cond = New-Object System.Windows.Automation.AndCondition(
            (New-Object System.Windows.Automation.PropertyCondition($script:AE::ProcessIdProperty, $script:TesterState.Process.Id)),
            (New-Object System.Windows.Automation.PropertyCondition($script:AE::ControlTypeProperty, $script:CT::Window)))
        foreach ($w in @($script:AE::RootElement.FindAll($script:TS::Descendants, $cond))) {
            try { if ($w.Current.NativeWindowHandle -ne $script:TesterState.Window.Current.NativeWindowHandle -and $w.Current.Name -like $Like -and ($Any -or $w.Current.ClassName -eq '#32770')) { return $w } } catch { }
        }
        Start-Sleep -Milliseconds 200
    } while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec)
    return $null
}

function Open-TesterResultsFile {
    <# Ctrl+O, then types the path into the Windows file dialog and presses Open, as a person would. Returns the dialog's fate. #>
    param([Parameter(Mandatory = $true)][string]$Path)
    Send-TesterKeys -Keys '^o' -AfterMs 600
    $dlg = Find-TesterDialog -TimeoutSec 8
    if (-not $dlg) { Write-TesterLog 'Ctrl+O: no file dialog appeared'; return $false }
    $dlgName = $dlg.Current.Name
    Write-TesterLog ("File dialog: '{0}'" -f $dlgName)
    $edit = $dlg.FindFirst($script:TS::Descendants, (New-Object System.Windows.Automation.AndCondition(
                (New-Object System.Windows.Automation.PropertyCondition($script:AE::AutomationIdProperty, '1148')),
                (New-Object System.Windows.Automation.PropertyCondition($script:AE::ControlTypeProperty, $script:CT::Edit)))))
    if (-not $edit) { $edit = $dlg.FindFirst($script:TS::Descendants, (New-Object System.Windows.Automation.PropertyCondition($script:AE::ControlTypeProperty, $script:CT::Edit))) }
    if (-not $edit) { Write-TesterLog 'File dialog: no file name box'; return $false }
    try { $edit.SetFocus() } catch { }
    Start-Sleep -Milliseconds 250
    # Type the path like a person (SetValue on the file name box is not picked up by the dialog).
    [System.Windows.Forms.SendKeys]::SendWait('^a')
    [System.Windows.Forms.SendKeys]::SendWait(($Path -replace '([+^%~(){}\[\]])', '{$1}'))
    Start-Sleep -Milliseconds 400
    [System.Windows.Forms.SendKeys]::SendWait('{ENTER}')
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $gone = $false
    while ($sw.Elapsed.TotalSeconds -lt 10) {
        $d = Find-TesterDialog -TimeoutSec 0.2 -Like $dlgName
        if (-not $d) { $gone = $true; break }
        Start-Sleep -Milliseconds 200
    }
    if (-not $gone) { Write-TesterLog 'File dialog still open after Enter; cancelling it'; [System.Windows.Forms.SendKeys]::SendWait('{ESC}'); return $false }
    if ($Path -match 'results.json$') { $script:TesterState.Shown = [System.IO.Path]::GetFullPath($Path) }
    return $true
}

# ---------------------------------------------------------------- reading the screen with the in-box Windows OCR
# The page content of the window is not exposed to UI Automation (test round 0 finding A-1), so the harness reads what a person sees
# from the screenshot with Windows.Media.Ocr (in-box WinRT). Public APIs only.

$script:TesterOcr = $null
function Initialize-TesterOcr {
    if ($script:TesterOcr) { return $true }
    try {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        [void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
        [void][Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
        [void][Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics, ContentType = WindowsRuntime]
        $asTask = @([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
        $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
        if (-not $engine) { return $false }
        $script:TesterOcr = [pscustomobject]@{ AsTask = $asTask; Engine = $engine }
        return $true
    } catch { Write-TesterLog "OCR not available: $($_.Exception.Message)"; return $false }
}

function Wait-TesterAsync {
    param($Op, [Type]$ResultType)
    $task = $script:TesterOcr.AsTask.MakeGenericMethod($ResultType).Invoke($null, @($Op))
    [void]$task.Wait(30000)
    return $task.Result
}

function Get-TesterOcr {
    <# OCR of a PNG (path or shot name). Returns @{ Text; Lines = @(@{Text; X; Y; W; H}) } in image pixels. Scales small images x2 first. #>
    param([Parameter(Mandatory = $true)][string]$Png)
    if (-not (Initialize-TesterOcr)) { return [pscustomobject]@{ Text = ''; Lines = @() } }
    $path = $(if (Test-Path -LiteralPath $Png) { $Png } else { Join-Path (Join-Path $script:TesterState.Evidence 'shots') $Png })
    $scale = 2
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('tester-ocr-{0}.png' -f [guid]::NewGuid().ToString('N'))
    $src = [System.Drawing.Image]::FromFile($path)
    $big = New-Object System.Drawing.Bitmap(($src.Width * $scale), ($src.Height * $scale))
    $g = [System.Drawing.Graphics]::FromImage($big); $g.InterpolationMode = 'HighQualityBicubic'; $g.DrawImage($src, 0, 0, $big.Width, $big.Height); $g.Dispose(); $src.Dispose()
    $big.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png); $big.Dispose()
    try {
        $file = Wait-TesterAsync ([Windows.Storage.StorageFile]::GetFileFromPathAsync($tmp)) ([Windows.Storage.StorageFile])
        $stream = Wait-TesterAsync ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
        $dec = Wait-TesterAsync ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
        $sb = Wait-TesterAsync ($dec.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
        $res = Wait-TesterAsync ($script:TesterOcr.Engine.RecognizeAsync($sb)) ([Windows.Media.Ocr.OcrResult])
        $lines = @()
        foreach ($l in $res.Lines) {
            $ws = @($l.Words)
            $x = ($ws | ForEach-Object { $_.BoundingRect.X } | Measure-Object -Minimum).Minimum
            $y = ($ws | ForEach-Object { $_.BoundingRect.Y } | Measure-Object -Minimum).Minimum
            $r = ($ws | ForEach-Object { $_.BoundingRect.X + $_.BoundingRect.Width } | Measure-Object -Maximum).Maximum
            $b = ($ws | ForEach-Object { $_.BoundingRect.Y + $_.BoundingRect.Height } | Measure-Object -Maximum).Maximum
            $lines += [pscustomobject]@{ Text = $l.Text; X = [int]($x / $scale); Y = [int]($y / $scale); W = [int](($r - $x) / $scale); H = [int](($b - $y) / $scale) }
        }
        try { $sb.Dispose(); $stream.Dispose() } catch { }
        return [pscustomobject]@{ Text = (($lines | ForEach-Object { $_.Text }) -join "`n"); Lines = $lines }
    } finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
}

function Get-TesterScreenText {
    <# Screenshot of the window plus its OCR text: what a person sees now. Returns @{ Shot; Text; Lines }. Also saves the text next to the shot. #>
    param([string]$Label = 'screen')
    $shot = Save-TesterShot -Label $Label
    if (-not $shot) { return [pscustomobject]@{ Shot = ''; Text = ''; Lines = @() } }
    $o = Get-TesterOcr -Png $shot
    $txtPath = Join-Path (Join-Path $script:TesterState.Evidence 'shots') ([System.IO.Path]::ChangeExtension($shot, '.txt'))
    [System.IO.File]::WriteAllText($txtPath, $o.Text, (New-Object System.Text.UTF8Encoding($true)))
    return [pscustomobject]@{ Shot = $shot; Text = $o.Text; Lines = $o.Lines }
}

function Test-TesterText {
    <# True when every pattern (regex, case-insensitive) appears in the text (OCR spacing is normalised). #>
    param([string]$Text, [string[]]$Pattern)
    $t = ($Text -replace '\s+', ' ')
    foreach ($p in $Pattern) { if ($t -notmatch $p) { return $false } }
    return $true
}

function Get-TesterExpectation {
    <# Lab-specific expected values (CA count, CA certificate end dates) live in a PRIVATE file outside the repository, never in this code.
       Path: $env:MSPKI_TESTER_EXPECT, else C:\ClaudeCode\private\tester-expect.json. $null when there is none (the check is then Info). #>
    $p = $(if ($env:MSPKI_TESTER_EXPECT) { $env:MSPKI_TESTER_EXPECT } else { 'C:\ClaudeCode\private\tester-expect.json' })
    if (-not (Test-Path -LiteralPath $p)) { return $null }
    try { return (Get-Content -LiteralPath $p -Raw | ConvertFrom-Json) } catch { return $null }
}
