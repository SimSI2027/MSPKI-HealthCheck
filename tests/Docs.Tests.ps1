# The testers' guide and the README describe the window as it is (audit 4 M-4): every page with its shortcut, the newest features, and
# none of the old window's words. The pages and their order are read from the window itself (MainWindow.xaml).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:testing = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\TESTING.md'))
    $script:readme = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'README.md'))
    $xaml = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\MainWindow.xaml'))
    $script:pages = @([regex]::Matches($xaml, '<TabItem x:Name="Tab\w+" Header="([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
    # The shortcut handler maps Ctrl+1..Ctrl+9 to the pages in that order.
    $app = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\GuiApp.ps1'))
    $script:ctrlDigits = @([regex]::Matches($app, "'D(\d)' \{ Select-MspkiGuiTab -Index (\d);") | Where-Object { [int]$_.Groups[2].Value -eq ([int]$_.Groups[1].Value - 1) } | ForEach-Object { [int]$_.Groups[1].Value })
}

Describe 'docs\TESTING.md and README.md match the window (audit 4 M-4)' {
    It 'the window has nine pages, each with a Ctrl+digit shortcut' {
        $script:pages.Count | Should -Be 9
        $script:ctrlDigits | Should -Be @(1..9)
    }

    It '<Doc> names every page with its own shortcut' -TestCases @(@{ Doc = 'TESTING' }, @{ Doc = 'README' }) {
        $text = $(if ($Doc -eq 'TESTING') { $script:testing } else { $script:readme })
        for ($i = 0; $i -lt $script:pages.Count; $i++) {
            $row = '(?m)^\|\s*' + [regex]::Escape($script:pages[$i]) + '\s*\|\s*Ctrl\+' + ($i + 1) + '\s*\|'
            $text | Should -Match $row -Because ('the page "{0}" is Ctrl+{1} in the window' -f $script:pages[$i], ($i + 1))
        }
    }

    It 'TESTING.md has a step for every feature a tester should try' {
        foreach ($w in @('Ctrl+K', 'tour', 'What to do about it', 'Discovery map', 'Timeline', 'What changed', 'Compare', 'Executive summary',
                'Explain', 'Learn', 'theme', 'high contrast', 'Keyboard only', 'Away from the office', 'Run as an administrator', 'F6')) {
            $script:testing | Should -Match ([regex]::Escape($w)) -Because "testers must be told how to try $w"
        }
    }

    It '<Doc> keeps none of the old window''s words' -TestCases @(@{ Doc = 'TESTING' }, @{ Doc = 'README' }) {
        $text = $(if ($Doc -eq 'TESTING') { $script:testing } else { $script:readme })
        foreach ($old in @('never run against a real AD CS', 'Summary tab', 'Run Log tab', 'Ctrl+1 to Ctrl+8', 'Discovery Map tab', 'ready for an audit')) {
            $text | Should -Not -Match ([regex]::Escape($old))
        }
    }

    It 'README describes Add-Type as it is: in-box assemblies only, nothing compiled' {
        $script:readme | Should -Not -Match 'no `Add-Type`,'
        $script:readme | Should -Match 'no `Add-Type` that compiles code'
    }
}
