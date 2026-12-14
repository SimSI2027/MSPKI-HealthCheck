# RECOVER-1 (2026-12-02): after an unattended session the owner found the desktop blocked by windows the sessions had left. These tests
# hold the fixes: no test can show a modal dialog on the real desktop or hand a file to the shell (one seam in the GUI, refused while the
# test guard is on), every window test runs under a time limit that closes its windows when it fails or hangs, and a leftover check finds
# (and can close) what a suite or harness left behind. Nothing here touches a lab server; probes use TestDrive and example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    $script:GuiApp = Join-Path $script:GuiFolder 'GuiApp.ps1'
    # The body of one function in a script file, as an AST (static checks run before any behaviour, so old code never shows anything).
    $script:FunctionAst = {
        param([string]$Path, [string]$Name)
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
        @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $Name }, $true))[0]
    }
    # The offset of the first command with this name in a function body, or -1.
    $script:FirstCall = {
        param($Fn, [string]$Command)
        $c = @($Fn.Body.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq $Command }, $true))
        if ($c.Count -eq 0) { return -1 }
        return ($c | ForEach-Object { $_.Extent.StartOffset } | Sort-Object)[0]
    }
    # Runs a script text in a child powershell.exe (STA, hidden console) and kills it after the time limit: a dialog it shows dies with it.
    $script:RunChild = {
        param([string]$Text, [int]$Seconds = 20)
        $file = Join-Path $TestDrive ('child-{0}.ps1' -f [guid]::NewGuid().ToString('N'))
        [System.IO.File]::WriteAllText($file, $Text, (New-Object System.Text.UTF8Encoding($true)))
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $psi.Arguments = ('-NoProfile -STA -NonInteractive -File "{0}"' -f $file)
        $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
        $proc = [System.Diagnostics.Process]::Start($psi)
        $so = $proc.StandardOutput.ReadToEndAsync(); $se = $proc.StandardError.ReadToEndAsync()
        if (-not $proc.WaitForExit($Seconds * 1000)) { try { $proc.Kill() } catch { $null = $_ }; [void]$proc.WaitForExit(5000); return 'TIMED OUT (a dialog was waiting for a click; the child was killed)' }
        $proc.WaitForExit()
        return ($so.Result + "`n" + $se.Result)
    }
}

Describe 'RECOVER-1: no test shows a dialog on the real desktop or hands a file to the shell' {
    It 'the test guard is on in every test process (TestHelpers.ps1 installs it)' {
        $g = [System.AppDomain]::CurrentDomain.GetData('MspkiTestDialogGuard')
        ($null -ne $g) | Should -BeTrue -Because 'the guard list must exist'
        ($g -is [System.Collections.IList]) | Should -BeTrue
    }

    It 'the GUI refuses a Windows message box while the guard is on: nothing is shown, the attempt is recorded and the caller fails' {
        $gui = $script:GuiFolder.Replace("'", "''")
        $r = & $script:RunChild @"
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
. '$gui\GuiApp.ps1'
`$g = New-Object System.Collections.ArrayList
[System.AppDomain]::CurrentDomain.SetData('MspkiTestDialogGuard', `$g)
try { Show-MspkiGuiMessage -Text 'RECOVER-1 probe' -Title 'RECOVER-1 probe' -Icon Warning; 'RESULT: SHOWN' } catch { 'RESULT: REFUSED ' + `$_.Exception.Message }
'GUARD: ' + `$g.Count + ' ' + (`$g -join '; ')
"@
        $r | Should -Match 'RESULT: REFUSED'
        $r | Should -Match 'GUARD: 1 .*message box.*RECOVER-1 probe'
    }

    It 'the open-file dialog goes through the same seam before anything is created or shown' {
        $fn = & $script:FunctionAst $script:GuiApp 'Invoke-MspkiGuiOpenDialog'
        $seam = & $script:FirstCall $fn 'Assert-MspkiGuiNoTestDialog'
        $seam | Should -BeGreaterThan -1 -Because 'Invoke-MspkiGuiOpenDialog must call the seam'
        $seam | Should -BeLessThan ($fn.Body.Extent.Text.IndexOf('ShowDialog') + $fn.Body.Extent.StartOffset)
        $seam | Should -BeLessThan ($fn.Body.Extent.Text.IndexOf('OpenFileDialog') + $fn.Body.Extent.StartOffset)
        # Behaviour (safe now that the static check passed): refused, recorded, no dialog.
        . $script:GuiApp
        $g = New-Object System.Collections.ArrayList; $old = [System.AppDomain]::CurrentDomain.GetData('MspkiTestDialogGuard')
        [System.AppDomain]::CurrentDomain.SetData('MspkiTestDialogGuard', $g)
        try { { Invoke-MspkiGuiOpenDialog } | Should -Throw -ExpectedMessage '*open-file dialog*' }
        finally { [System.AppDomain]::CurrentDomain.SetData('MspkiTestDialogGuard', $old) }
        $g.Count | Should -Be 1
    }

    It 'Open-MspkiGuiPath hands nothing to the shell (no browser, Explorer or "open with" window) while the guard is on' {
        $fn = & $script:FunctionAst $script:GuiApp 'Open-MspkiGuiPath'
        $seam = & $script:FirstCall $fn 'Assert-MspkiGuiNoTestDialog'
        $seam | Should -BeGreaterThan -1 -Because 'Open-MspkiGuiPath must call the seam'
        $seam | Should -BeLessThan (& $script:FirstCall $fn 'Invoke-Item')
        . $script:GuiApp
        $file = Join-Path $TestDrive 'probe.html'; [System.IO.File]::WriteAllText($file, '<html><title>probe</title></html>')
        $g = New-Object System.Collections.ArrayList; $old = [System.AppDomain]::CurrentDomain.GetData('MspkiTestDialogGuard')
        [System.AppDomain]::CurrentDomain.SetData('MspkiTestDialogGuard', $g)
        try { { Open-MspkiGuiPath -Path $file -What 'HTML report' } | Should -Throw -ExpectedMessage '*shell*' }
        finally { [System.AppDomain]::CurrentDomain.SetData('MspkiTestDialogGuard', $old) }
        $g.Count | Should -Be 1
        ($g -join ' ') | Should -Match 'probe\.html'
    }

    It 'outside tests (no guard) the seam lets the dialog through: the product is unchanged for users' {
        . $script:GuiApp
        $old = [System.AppDomain]::CurrentDomain.GetData('MspkiTestDialogGuard')
        [System.AppDomain]::CurrentDomain.SetData('MspkiTestDialogGuard', $null)
        try { { Assert-MspkiGuiNoTestDialog -What 'a message box' } | Should -Not -Throw }
        finally { [System.AppDomain]::CurrentDomain.SetData('MspkiTestDialogGuard', $old) }
    }
}

Describe 'RECOVER-1: window tests run under a time limit that closes their windows' {
    It 'every test file that shows a window runs it through Invoke-TestStaWindow and closes it in a finally block' {
        $bad = New-Object System.Collections.ArrayList
        foreach ($f in @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.Tests.ps1')) {
            $t = [System.IO.File]::ReadAllText($f.FullName)
            if ($t -notmatch '\$win\.Show\(\)') { continue }
            if ($t -match '\$ps2?\.Invoke\(\)') { [void]$bad.Add($f.Name + ': unbounded $ps.Invoke()') }
            if ($t -notmatch 'Invoke-TestStaWindow') { [void]$bad.Add($f.Name + ': no Invoke-TestStaWindow') }
            if ($t -notmatch '(?s)finally\s*\{[^}]*Close-TestStaRunspace') { [void]$bad.Add($f.Name + ': no Close-TestStaRunspace in finally') }
        }
        $bad.Count | Should -Be 0 -Because ($bad -join '; ')
    }

    It 'Invoke-TestStaWindow ends a window script that never returns: its window is closed, the script stops, the test fails and it is recorded' {
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = [System.Threading.ApartmentState]::STA
        $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
        $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript({
                Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
                $w = New-Object System.Windows.Window
                $w.Title = 'RECOVER-1 stuck-window probe'; $w.WindowStartupLocation = 'Manual'; $w.Left = -32000; $w.Top = 0; $w.Width = 300; $w.Height = 200
                $w.ShowInTaskbar = $false; $w.ShowActivated = $false
                $w.Show()
                # A nested message loop that nobody ends: what a modal dialog or a wait without a limit does to a test.
                [System.Windows.Threading.Dispatcher]::PushFrame((New-Object System.Windows.Threading.DispatcherFrame))
                'AFTER'
            }.ToString())
        $old = [System.AppDomain]::CurrentDomain.GetData('MspkiTestWindowTimeouts')
        $rec = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
        [System.AppDomain]::CurrentDomain.SetData('MspkiTestWindowTimeouts', $rec)
        try {
            { Invoke-TestStaWindow -PowerShell $ps -TimeoutSeconds 3 } | Should -Throw -ExpectedMessage '*did not finish within 3 s*windows were closed*ended*'
            $rec.Count | Should -Be 1
            $ps.InvocationStateInfo.State | Should -Not -Be 'Running'
            $left = @(Get-TestLeftover | Where-Object { $_.Title -eq 'RECOVER-1 stuck-window probe' })
            $left.Count | Should -Be 0 -Because 'the probe window must be closed'
        }
        finally {
            [System.AppDomain]::CurrentDomain.SetData('MspkiTestWindowTimeouts', $old)
            [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose()
        }
    }

    It 'Invoke-TestStaWindow returns the script output when the script finishes in time' {
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = [System.Threading.ApartmentState]::STA
        $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
        $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript({ 'one'; 'two' }.ToString())
        try { $out = @(Invoke-TestStaWindow -PowerShell $ps -TimeoutSeconds 30) }
        finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
        $out | Should -Be @('one', 'two')
    }
}

Describe 'RECOVER-1: the leftover check' {
    It 'finds a PowerShell process left with a product-titled window, and Close-TestLeftover ends it' {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $psi.Arguments = '-NoProfile -STA -NonInteractive -Command "Add-Type -AssemblyName PresentationFramework; $w = New-Object System.Windows.Window; $w.Title = ''MSPKI Health Check leftover probe''; $w.WindowStartupLocation = ''Manual''; $w.Left = -32000; $w.Top = 0; $w.Width = 300; $w.Height = 200; $w.ShowInTaskbar = $false; $w.ShowActivated = $false; [void]$w.ShowDialog()"'
        $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
        $proc = [System.Diagnostics.Process]::Start($psi)
        try {
            $sw = [System.Diagnostics.Stopwatch]::StartNew(); $hit = @()
            while ($sw.Elapsed.TotalSeconds -lt 30 -and @($hit | Where-Object { $_.Kind -eq 'Window' }).Count -eq 0) {
                Start-Sleep -Milliseconds 300
                $hit = @(Get-TestLeftover | Where-Object { $_.ProcessId -eq $proc.Id })
            }
            @($hit | Where-Object { $_.Kind -eq 'Window' -and $_.Title -eq 'MSPKI Health Check leftover probe' }).Count | Should -Be 1
            @($hit | Where-Object { $_.Kind -eq 'Process' }).Count | Should -Be 1 -Because 'a child of the test process'
            $closed = @(Close-TestLeftover -Leftover $hit)
            $closed.Count | Should -BeGreaterThan 0
            $proc.WaitForExit(15000) | Should -BeTrue
        }
        finally { if (-not $proc.HasExited) { $proc.Kill() } }
    }

    It 'a window title counts only when the page is one the product or a test opens, not the project''s web page in a browser (REL-2D, C3B-02)' {
        foreach ($t in 'MSPKI Health Check', 'MSPKI Health Check - corp.example.test - Microsoft Edge', 'MSPKI Health Check - corp.example.test and 3 more pages - Work - Browser',
            ('MSPKI Health Check ' + [char]0xB7 + ' interactive demo - Browser'), 'PKI health summary: corp.example.test - Browser', 'PKI health summary - Browser') {
            Test-TestLeftoverTitle -Title $t | Should -BeTrue -Because $t
        }
        foreach ($t in ('Release MSPKI Health Check v0.1.0-test2 (test release 2) ' + [char]0xB7 + ' owner/MSPKI-HealthCheck ' + [char]0xB7 + ' GitHub - Browser'),
            'GitHub - owner/MSPKI-HealthCheck: MSPKI Health Check, a read-only check - Browser', 'MSPKI Health Check v0.1.0-test2 (test release 2) - Mail', 'Notes about the MSPKI Health Check - Editor', '') {
            Test-TestLeftoverTitle -Title $t | Should -BeFalse -Because $t
        }
        (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'TestHelpers.ps1') -Raw) | Should -Match '(?s)function Get-TestLeftover \{.*elseif \(Test-TestLeftoverTitle -Title \$title\)'
    }

    It 'never lists the process that asks, or its ancestors (the harness itself)' {
        $mine = @(Get-TestLeftover | Where-Object { $_.ProcessId -eq $PID })
        $mine.Count | Should -Be 0
    }

    It 'returns its leftovers one by one, so a count is the number of leftovers (none means 0, not one empty list)' {
        # The end-of-suite check and the harness count @(Get-TestLeftover) directly; a wrapped array made "clean" impossible.
        $one = @(Get-TestLeftover -IgnoreProcessId @(Get-CimInstance Win32_Process | ForEach-Object { [int]$_.ProcessId }) -RepoRoot 'C:\no-such-repo-for-this-test')
        @($one | Where-Object { $_ -is [System.Array] }).Count | Should -Be 0 -Because 'no element may itself be a list'
        @($one | Where-Object { $_.Kind -ne 'Window' }).Count | Should -Be 0 -Because 'with every process ignored and no repository, no process can be listed'
        foreach ($x in $one) { $x.Kind | Should -BeIn @('Window', 'Unknown') }
    }
}
