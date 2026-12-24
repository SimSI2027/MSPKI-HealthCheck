# Found by a live run in the window: the theme was changed while a run was in progress, and the area bars of the Overview kept the colours of the other theme until the run
# ended (nothing is redrawn while there is no score yet). What the code colours follows the theme by itself.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:Folder = Join-Path $TestDrive 'run'
    $script:File = New-Gui9EstateFile -Folder $script:Folder
    $script:Got = (Invoke-Gui9Sta -Arguments @((Join-Path $script:RepoRoot 'src\Gui'), $script:ModulePath, $script:File, $TestDrive) -Script ($script:Gui9Open + @'
    $colours = {
        $bars = @(foreach ($b in @($ui.AreaPanel.Children)) { foreach ($c in @($b.Content.Children)) { if ($c -is [System.Windows.Controls.Grid]) { foreach ($x in @($c.Children)) {
                                if ($x -is [System.Windows.Controls.Border]) { 'track ' + $x.Background.Color }
                                elseif ($x -is [System.Windows.Controls.Grid]) { foreach ($y in @($x.Children)) { 'fill ' + $y.Background.Color } } } } } })
        [pscustomobject]@{ Bars = $bars; Ring = [string]$ui.ScoreArc.Stroke.Color; Track = [string]$win.FindResource('B.Divider').Color; Accent = [string]$win.FindResource('B.Accent').Color }
    }
    Set-MspkiGuiTheme -Mode Dark -Force; & $settle
    # the start of a run, as the window does it: no score yet, the areas wait
    $g.Score = $null; $g.Actions = $null
    Enter-MspkiGuiRunningMode; & $settle
    $r = [ordered]@{ Dark = (& $colours) }
    Set-MspkiGuiTheme -Mode Light -Force; & $settle
    $r.Light = (& $colours)
    $win.Close()
    [pscustomobject]$r
'@))
}
Describe 'the theme changes while a run is in progress' {
    It 'the test sees the bars of the areas, and the two themes differ' { @($Got.Dark.Bars).Count | Should -BeGreaterThan 4; $Got.Dark.Track | Should -Not -Be $Got.Light.Track }
    It 'before the change every bar has the colour of its theme' { @($Got.Dark.Bars | Where-Object { $_ -ne ('track ' + $Got.Dark.Track) }).Count | Should -Be 0 }
    It 'after the change every bar has the colour of the new theme' { @($Got.Light.Bars | Where-Object { $_ -ne ('track ' + $Got.Light.Track) }).Count | Should -Be 0 }
    It 'the progress ring has the colour of the new theme' { $Got.Light.Ring | Should -Be $Got.Light.Accent }
}