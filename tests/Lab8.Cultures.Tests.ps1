# The product must find the same on every computer, whatever its language settings. Measured on a simulated estate: under Turkish settings ten findings were missing,
# current CA certificates were called historical and a failure became a warning, because PowerShell's -match compares letters in the language of the user (the Turkish
# capital I is not the capital of i). German, French and Japanese settings changed dates and decimal signs in the evidence; Thai settings change the year itself.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:Out = Join-Path $script:RepoRoot ('out\test-culture-{0}' -f [guid]::NewGuid().ToString('N').Substring(0, 8))
    [void][IO.Directory]::CreateDirectory($script:Out)
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $head = "param([string]`$Culture, [string]`$Repo, [string]`$Out)`r`n`$ErrorActionPreference = 'Stop'`r`n`$c = [Globalization.CultureInfo]::GetCultureInfo(`$Culture)`r`n[Threading.Thread]::CurrentThread.CurrentCulture = `$c; [Threading.Thread]::CurrentThread.CurrentUICulture = `$c`r`n"
    # The real engine on the simulated world of the demo (no network), and the report of a saved file.
    [IO.File]::WriteAllText((Join-Path $script:Out 'engine.ps1'), ($head + @"
& (Join-Path `$Repo 'tools\dev\demo-site\Invoke-MspkiScenario.ps1') -ScenarioPath (Join-Path `$Repo 'tools\dev\demo-site\estate\two-hierarchies.json') -ExtraPki (Join-Path `$Repo 'tools\dev\demo-site\estate\pki') -Output (Join-Path `$Out `$Culture) -Commit same | Out-Null
'after the run: ' + [Threading.Thread]::CurrentThread.CurrentCulture.Name
`$r = Export-MspkiReportFromResults -ResultsPath (Join-Path `$Repo 'tests\fixtures\demo-results.json') -OutputFolder (Join-Path `$Out (`$Culture + '-report'))
'after the report: ' + [Threading.Thread]::CurrentThread.CurrentCulture.Name
"@), $utf8)
    # The window, built as the entry script builds it, never shown.
    [IO.File]::WriteAllText((Join-Path $script:Out 'window.ps1'), ($head + @"
Import-Module (Join-Path `$Repo 'src\MspkiHealthCheck.psd1') -Force
foreach (`$f in 'GuiModel', 'GuiView', 'GuiEntity', 'GuiApp') { . (Join-Path `$Repo ('src\Gui\' + `$f + '.ps1')) }
Import-MspkiGuiAssembly
`$w = Initialize-MspkiGuiApplication -ModulePath (Join-Path `$Repo 'src\MspkiHealthCheck.psd1') -XamlPath (Join-Path `$Repo 'src\Gui\MainWindow.xaml') -OutputPath `$Out
'window: [' + [Threading.Thread]::CurrentThread.CurrentCulture.Name + ']'
`$rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace(); `$rs.Open()
`$ps = [powershell]::Create(); `$ps.Runspace = `$rs
[void]`$ps.AddScript({ 'worker: [' + [Threading.Thread]::CurrentThread.CurrentCulture.Name + '] ' + ('Issuing' -match '^[a-z]+`$') })
`$ps.Invoke(); `$ps.Dispose(); `$rs.Dispose(); `$w.Close()
"@), $utf8)
    $run = {
        param([string]$Script, [string]$Culture)
        $log = Join-Path $script:Out ('{0}-{1}.txt' -f $Script, $Culture)
        $p = Start-Process powershell.exe -ArgumentList '-NoProfile', '-STA', '-File', (Join-Path $script:Out ($Script + '.ps1')), '-Culture', $Culture, '-Repo', $script:RepoRoot, '-Out', $script:Out -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError ($log + '.err')
        [void]$p.Handle
        return $p
    }
    # All at once: they do not depend on each other.
    $script:Procs = @((& $run 'engine' 'en-US'), (& $run 'engine' 'tr-TR'), (& $run 'engine' 'th-TH'), (& $run 'window' 'tr-TR'))
    foreach ($p in $script:Procs) { if (-not $p.WaitForExit(400000)) { $p.Kill() } }
    $script:Text = { param([string]$Name) $f = Join-Path $script:Out $Name; if (Test-Path -LiteralPath $f) { [IO.File]::ReadAllText($f).Trim() } else { '' } }
}
AfterAll {
    foreach ($p in @($script:Procs)) { if ($p -and -not $p.HasExited) { $p.Kill() } }
    if ($script:Out -and (Test-Path -LiteralPath $script:Out)) { Remove-Item -LiteralPath $script:Out -Recurse -Force }
}

Describe 'The result does not depend on the language settings of the user' {
    It 'the engine writes the same results file under <C> settings as under English ones' -ForEach @(@{ C = 'tr-TR' }, @{ C = 'th-TH' }) {
        (& $script:Text ('engine-{0}.txt.err' -f $C)) | Should -BeNullOrEmpty
        $en = & $script:Text 'en-US\two-hierarchies\results.json'; $other = & $script:Text ('{0}\two-hierarchies\results.json' -f $C)
        $en.Length | Should -BeGreaterThan 100000
        $a = @((ConvertFrom-Json $en).Findings | ForEach-Object { '{0}|{1}|{2}|{3}' -f $_.Target, $_.Status, $_.StatusCode, $_.Message }); $b = @((ConvertFrom-Json $other).Findings | ForEach-Object { '{0}|{1}|{2}|{3}' -f $_.Target, $_.Status, $_.StatusCode, $_.Message })
        @($a | Where-Object { $b -cnotcontains $_ } | Select-Object -First 3) | Should -BeNullOrEmpty -Because 'every finding of the English run is there'
        ($other -ceq $en) | Should -BeTrue -Because 'the two files are equal to the last byte'
    }
    It 'the report of a saved file is the same under <C> settings' -ForEach @(@{ C = 'tr-TR' }, @{ C = 'th-TH' }) {
        foreach ($n in 'findings.csv', 'report.html') {
            $en = & $script:Text ('en-US-report\{0}' -f $n); $en.Length | Should -BeGreaterThan 1000
            ((& $script:Text ('{0}-report\{1}' -f $C, $n)) -ceq $en) | Should -BeTrue -Because $n
        }
    }
    It 'the caller gets its own settings back after a run and after a report' {
        $t = & $script:Text 'engine-tr-TR.txt'
        $t | Should -Match 'after the run: tr-TR'
        $t | Should -Match 'after the report: tr-TR'
    }
    It 'the window and the workers it starts compare text the same way everywhere' {
        (& $script:Text 'window-tr-TR.txt.err') | Should -BeNullOrEmpty
        $t = & $script:Text 'window-tr-TR.txt'
        $t | Should -Match 'window: \[\]' -Because 'the invariant culture has no name'
        $t | Should -Match 'worker: \[\] True'
    }
}

Describe 'Dates in evidence' {
    It 'the next update of a CRL is written as yyyy-MM-dd, not in the format of the user' {
        $src = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Analyzers\EndpointHealth.ps1'))
        $src | Should -Not -Match "'base' \}\), \`$crl\.NextUpdate\)\)"
    }
}