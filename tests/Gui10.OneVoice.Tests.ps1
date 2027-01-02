# GUI-10, moment 8 (docs\GUI-10.md): one voice on all pages. The same state has the same words wherever it is met:
#   no run yet / the run is going on / the results are arriving   Get-MspkiGuiWaitText      (tests\Gui10.WayIn.Tests.ps1 holds these)
#   a search or a filter leaves nothing                           Get-MspkiGuiNoMatchText
#   the run on show has none of what the page shows               Get-MspkiGuiNoneText      ("This run found no ..."; "has no findings")
#   a check did not happen                                        "Could not check" (the status word), with the reason beside it
#   nothing to do                                                 "Nothing needs action"
# The table is in docs\GUI-DESIGN.md section 9; this file holds the functions, the words in the source, and the window.
# Data from the product's own fixture and functions (example.test names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel', 'GuiView') { . (Join-Path $script:GuiFolder ($f + '.ps1')) }
    $script:Fixture = Join-Path $script:FixturePath 'demo-results-v2.json'
    $script:HasNoMatch = [bool](Get-Command Get-MspkiGuiNoMatchText -ErrorAction SilentlyContinue)
    $script:HasNone = [bool](Get-Command Get-MspkiGuiNoneText -ErrorAction SilentlyContinue)

    # Every text a user can read in the window's source: the literals of the scripts (comments are not tokens of this kind) and the
    # Text, ToolTip, Content, Header and accessible names of the XAML.
    $script:Literals = New-Object System.Collections.ArrayList
    foreach ($file in @(Get-ChildItem -LiteralPath $script:GuiFolder -Filter '*.ps1')) {
        $tokens = $null; $errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
        foreach ($t in @($tokens | Where-Object { $_.Kind -in @('StringLiteral', 'StringExpandable', 'HereStringLiteral', 'HereStringExpandable') })) {
            $v = [string]$t.Value; if (-not $v) { $v = [string]$t.Text }
            if ($v.Length -ge 12 -and $v -match '\s') { [void]$script:Literals.Add([pscustomobject]@{ File = $file.Name; Line = $t.Extent.StartLineNumber; Text = $v }) }
        }
    }
    $n = 0
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $script:GuiFolder 'MainWindow.xaml'))) {
        $n++
        if ($line -match '^\s*<!--') { continue }
        foreach ($m in [regex]::Matches($line, '\b(Text|ToolTip|Content|Header|AutomationProperties\.Name|AutomationProperties\.HelpText)="([^"{][^"]{11,})"')) { [void]$script:Literals.Add([pscustomobject]@{ File = 'MainWindow.xaml'; Line = $n; Text = $m.Groups[2].Value }) }
    }

    function Invoke-InStaRunspace {
        param([string]$Script, [object[]]$Arguments = @())
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = [System.Threading.ApartmentState]::STA; $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread; $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript($Script); foreach ($a in $Arguments) { [void]$ps.AddArgument($a) }
        try {
            $out = @((Invoke-TestStaWindow -PowerShell $ps))
            if ($ps.Streams.Error.Count -gt 0) { throw ($ps.Streams.Error | ForEach-Object { $_.ToString() }) -join '; ' }
            return $out
        }
        finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    }
}

Describe 'A search or a filter leaves nothing (Get-MspkiGuiNoMatchText)' {
    It 'says which thing, and what it did not match: the search, the filters, or both' {
        $script:HasNoMatch | Should -BeTrue
        Get-MspkiGuiNoMatchText -What 'finding' | Should -Be 'No finding matches the search and the filters.'
        Get-MspkiGuiNoMatchText -What 'term or concept' -By Search | Should -Be 'No term or concept matches the search.'
        Get-MspkiGuiNoMatchText -What 'object on the map' -By Filters | Should -Be 'No object on the map matches the filters.'
    }
}

Describe 'The run on show has none (Get-MspkiGuiNoneText)' {
    It 'says so in one pattern' {
        $script:HasNone | Should -BeTrue
        # Things of the PKI are found or not; its findings belong to the run itself.
        Get-MspkiGuiNoneText -What 'objects' | Should -Be 'This run found no objects.'
        Get-MspkiGuiNoneText -What 'CA certificate or published address to draw' | Should -Be 'This run found no CA certificate or published address to draw.'
        Get-MspkiGuiNoneText -What 'findings' -Own | Should -Be 'This run has no findings.'
    }
}

Describe 'The words in the source of the window' {
    It 'the scan reads the scripts and the XAML' {
        $script:Literals.Count | Should -BeGreaterThan 2000
        @($script:Literals | Where-Object { $_.File -eq 'MainWindow.xaml' }).Count | Should -BeGreaterThan 300
    }

    It 'every "No ... matches" sentence has the one pattern' {
        $hits = @($script:Literals | Where-Object { $_.Text -cmatch '\bNo [a-z][a-z -]* match(es)?\b' })
        $hits.Count | Should -BeGreaterThan 0
        # Allowed beside the sentence: the function's own format string, and a title of a few words ("No address matches").
        $bad = @($hits | Where-Object { $_.Text -cnotmatch '\bNo [a-z][a-z -]* matches the (search|filters|search and the filters)[.,]' -and $_.Text -cnotmatch "^No \{0\} matches " -and $_.Text -cnotmatch '^No [a-z][a-z -]* matches$' } | ForEach-Object { '{0}:{1} {2}' -f $_.File, $_.Line, $_.Text })
        $bad | Should -BeNullOrEmpty
    }

    It 'no sentence says it another way' {
        $other = 'matches the current filters', 'matches these filters', 'matches the filter\.', 'matches the search and filters', 'Nothing on the map matches', 'This run (recorded|saw|holds|lists) no ', 'Nothing needs attention', 'Nothing to fix'
        foreach ($re in $other) {
            @($script:Literals | Where-Object { $_.Text -cmatch $re } | ForEach-Object { '{0}:{1} {2}' -f $_.File, $_.Line, $_.Text }) | Should -BeNullOrEmpty -Because $re
        }
    }

    It 'the status word is "Could not check": no page writes "Cannot check" or "Couldn''t check" as a status' {
        @($script:Literals | Where-Object { $_.Text -cmatch "^(Cannot check|Can not check|Couldn't check|Could not be checked|Not checkable)\b" } | ForEach-Object { '{0}:{1} {2}' -f $_.File, $_.Line, $_.Text }) | Should -BeNullOrEmpty
        @($script:Literals | Where-Object { $_.Text -ceq 'Could not check' -or $_.Text -cmatch '^Could not check: ' }).Count | Should -BeGreaterThan 3
    }

    It 'a page before the first run begins with "No results yet", during a run with "The run is in progress", and never another beginning' {
        @($script:Literals | Where-Object { $_.Text -cmatch '^(No data yet|Nothing yet|No run yet|There are no results|Run in progress|A run is running)\b' } | ForEach-Object { '{0}:{1} {2}' -f $_.File, $_.Line, $_.Text }) | Should -BeNullOrEmpty
    }
}

Describe 'The table of the one voice (docs\GUI-DESIGN.md)' {
    It 'names every state with its sentence' {
        $doc = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\GUI-DESIGN.md'))
        $doc | Should -Match 'One voice'
        foreach ($s in 'No results yet. Run the health check, or open an earlier run, to see', 'The run is in progress. This page shows', 'The results are arriving. This page shows', 'matches the search and the filters.', 'This run found no', 'This run has no findings', 'Could not check', 'Nothing needs action', 'Get-MspkiGuiWaitText', 'Get-MspkiGuiNoMatchText', 'Get-MspkiGuiNoneText') {
            $doc | Should -Match ([regex]::Escape($s)) -Because $s
        }
    }
}

Describe 'The window: the same state, the same words' {
    BeforeAll {
        $script:Out = Join-Path $TestDrive 'out'
        $script:Run = Join-Path $script:Out 'run-now\results.json'
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $script:Run)); [IO.File]::Copy($script:Fixture, $script:Run, $true)
        $script:W = (Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $script:Run, $script:Out) -Script {
                param($folder, $module, $run, $outRoot)
                Import-Module $module -Force
                . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
                Import-MspkiGuiAssembly
                function Show-MspkiGuiMessage { param([string]$Text, [string]$Title, [string]$Icon) }
                function Set-MspkiGuiClipboard { param([string]$Text) return $true }
                $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
                $g = $script:MspkiGui; $ui = $g.Ui
                $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.ShowInTaskbar = $false; $win.Show(); [void]$win.Activate()
                Wait-MspkiGuiIdle -Rounds 3
                $r = [ordered]@{}
                $d = Read-MspkiGuiResults -Path $run
                Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $run); ResultsPath = $run; ReportPath = ''; LogPath = '' })
                Wait-MspkiGuiIdle -Rounds 6
                $none = 'zz-no-such-text-zz'
                # Findings
                Select-MspkiGuiTab -Index 1; Wait-MspkiGuiIdle -Rounds 4
                $ui.FltText.Text = $none; Wait-MspkiGuiIdle -Rounds 6
                $r.Findings = [string]$ui.TxtGridEmpty.Text; $r.FindingsShown = [bool]$ui.TxtGridEmpty.IsVisible
                $ui.FltText.Text = ''; Wait-MspkiGuiIdle -Rounds 3
                # Objects
                Select-MspkiGuiTab -Index 4; Wait-MspkiGuiIdle -Rounds 4
                $ui.FltObj.Text = $none; Wait-MspkiGuiIdle -Rounds 6
                $r.Objects = [string]$ui.TxtObjEmpty.Text; $r.ObjectsShown = [bool]$ui.TxtObjEmpty.IsVisible
                $ui.FltObj.Text = ''; Wait-MspkiGuiIdle -Rounds 3
                # Run log (the fixture has no log beside it: the page says that, in its own sentence)
                Select-MspkiGuiTab -Index 7; Wait-MspkiGuiIdle -Rounds 3
                $r.Log = [string]$ui.TxtLogEmpty.Text
                # (The Templates view of "CAs and templates" says the same sentence; tests\Gui1.PkiWindow.Tests.ps1 reads it on a run with a template matrix.)

                # Learn
                Select-MspkiGuiTab -Index 8; Wait-MspkiGuiIdle -Rounds 3
                $ui.FltLearn.Text = $none; Wait-MspkiGuiIdle -Rounds 4
                $r.LearnShown = [bool]$ui.LearnEmpty.IsVisible
                $texts = New-Object System.Collections.ArrayList; $stack = New-Object System.Collections.Stack; $stack.Push($ui.LearnEmpty)
                while ($stack.Count -gt 0) { $e = $stack.Pop(); if ($e -is [System.Windows.Controls.TextBlock] -and [string]$e.Text -match '\s') { [void]$texts.Add([string]$e.Text) }; $c = 0; try { $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e) } catch { $c = 0 }; for ($i = 0; $i -lt $c; $i++) { $stack.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } }
                $r.Learn = ($texts -join ' | ')
                $ui.FltLearn.Text = ''; Wait-MspkiGuiIdle -Rounds 2
                # The Overview of a run where nothing needs action is not in this fixture; the sentence is static text of the page.
                $win.Close()
                [pscustomobject]$r
            })[-1]
    }

    It 'Findings and Objects say it with the one sentence' {
        $script:W.FindingsShown | Should -BeTrue
        $script:W.Findings | Should -Be 'No finding matches the search and the filters.'
        $script:W.ObjectsShown | Should -BeTrue
        $script:W.Objects | Should -BeLike 'No object matches the search and the filters.*'

    }

    It 'Learn, which has a search and no filter, says "the search"' {
        $script:W.LearnShown | Should -BeTrue
        $script:W.Learn | Should -Match 'No term or concept matches the search\.'
    }

    It 'the run log says why it is empty in a sentence of its own' {
        $script:W.Log | Should -Match '^(No log for this run: |The log fills in while a run is in progress\.)'
    }
}
