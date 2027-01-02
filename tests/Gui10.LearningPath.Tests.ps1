# GUI-10, moments 3 and 5 (docs\GUI-10.md): the learning path inside Learn. Seven stops of about two minutes, built from the user's own PKI
# when a run is on show and from the example company when none is; each stop points at the real thing in the window; progress is kept; every
# stop can be skipped; an expert never has to see it. It teaches only what a public source confirms: every stop names its sources, and every
# address is listed in docs\KNOWLEDGE-SOURCES.md. It never changes the score or the exit code (it reads the run and nothing else).
# Data from the product's own fixture and functions (example.test names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel', 'GuiView', 'GuiEntity', 'GuiState', 'GuiPalette', 'GuiLearn', 'GuiPki', 'GuiQuantum') { . (Join-Path $script:GuiFolder ($f + '.ps1')) }
    $script:DataFile = Join-Path $script:RepoRoot 'src\Knowledge\LearningPath.psd1'
    $script:Raw = $null
    if (Test-Path -LiteralPath $script:DataFile) { $script:Raw = Import-PowerShellDataFile -LiteralPath $script:DataFile }
    $script:Fixture = Join-Path $script:FixturePath 'demo-results-v2.json'
    $script:Data = Read-MspkiGuiResults -Path $script:Fixture
    $script:Words = { param($stop) $t = @([string]$stop.Lead) + @($stop.Text) + @($stop.Sections | ForEach-Object { @([string]$_.Heading) + @($_.Lines) }) + @([string]$stop.Remember); @((($t -join ' ') -split '\s+') | Where-Object { $_ }).Count }
    $script:AllText = { param($stop) (@([string]$stop.Title, [string]$stop.Lead) + @($stop.Text) + @($stop.Sections | ForEach-Object { @([string]$_.Heading) + @($_.Lines) }) + @([string]$stop.Remember) + @($stop.Example) + @([string]$stop.Show.Text)) -join "`n" }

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

Describe 'The learning path as data (src\Knowledge\LearningPath.psd1)' {
    It 'is data only: literals, read with Import-PowerShellDataFile, nothing that runs' {
        Test-Path -LiteralPath $script:DataFile | Should -BeTrue
        $tokens = $null; $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($script:DataFile, [ref]$tokens, [ref]$errors)
        @($errors).Count | Should -Be 0
        @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -or $n -is [System.Management.Automation.Language.ScriptBlockExpressionAst] -or $n -is [System.Management.Automation.Language.ExpandableStringExpressionAst] -or $n -is [System.Management.Automation.Language.MemberExpressionAst] }, $true)).Count | Should -Be 0
        @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] -and $n.VariablePath.UserPath -notin @('true', 'false', 'null') }, $true)).Count | Should -Be 0
    }

    It 'has six to eight stops, and the six subjects the path has to teach' {
        $keys = @($script:Raw.Stops | ForEach-Object { [string]$_.Key })
        $keys.Count | Should -BeGreaterOrEqual 6
        $keys.Count | Should -BeLessOrEqual 8
        @($keys | Select-Object -Unique).Count | Should -Be $keys.Count
        foreach ($k in 'ca', 'trust', 'crl', 'enrol', 'quantum', 'move') { $keys | Should -Contain $k }
        # The order a learner needs: what a CA is, then trust, and the CRL before enrolment, quantum and the move.
        [array]::IndexOf($keys, 'ca') | Should -Be 0
        [array]::IndexOf($keys, 'trust') | Should -BeLessThan ([array]::IndexOf($keys, 'crl'))
        [array]::IndexOf($keys, 'crl') | Should -BeLessThan ([array]::IndexOf($keys, 'enrol'))
        [array]::IndexOf($keys, 'quantum') | Should -BeLessThan ([array]::IndexOf($keys, 'move'))
    }

    It 'every stop is complete: title, first sentence, text, what to remember, what to show, the example company and sources' {
        foreach ($s in @($script:Raw.Stops)) {
            foreach ($p in 'Title', 'Lead', 'Remember') { [string]$s[$p] | Should -Not -BeNullOrEmpty -Because ('{0}.{1}' -f $s.Key, $p) }
            (@($s.Text | Where-Object { $_ }).Count + @($s.Sections | Where-Object { $null -ne $_ }).Count) | Should -BeGreaterOrEqual 2 -Because $s.Key
            [string]$s.Show.Text | Should -Not -BeNullOrEmpty -Because $s.Key
            [string]$s.Show.Command | Should -Not -BeNullOrEmpty -Because $s.Key
            @($s.Example | Where-Object { $_ }).Count | Should -BeGreaterOrEqual 1 -Because $s.Key
            @($s.Sources | Where-Object { $_ }).Count | Should -BeGreaterOrEqual 1 -Because $s.Key
            foreach ($sec in @($s.Sections | Where-Object { $null -ne $_ })) { [string]$sec.Heading | Should -Not -BeNullOrEmpty; @($sec.Lines).Count | Should -BeGreaterOrEqual 1 }
        }
    }

    It 'every stop reads in about two minutes (110 to 460 words: two minutes at 230 words a minute)' {
        foreach ($s in @($script:Raw.Stops)) {
            $n = & $script:Words $s
            $n | Should -BeGreaterOrEqual 110 -Because ('{0} has {1} words' -f $s.Key, $n)
            $n | Should -BeLessOrEqual 460 -Because ('{0} has {1} words' -f $s.Key, $n)
        }
    }

    It 'teaches only what a public source confirms: every source has a title, a publisher and an https address, is used, and is listed in docs\KNOWLEDGE-SOURCES.md' {
        $byId = @{}
        foreach ($src in @($script:Raw.Sources)) {
            [string]$src.Id | Should -Not -BeNullOrEmpty
            [string]$src.Title | Should -Not -BeNullOrEmpty
            [string]$src.Publisher | Should -Not -BeNullOrEmpty
            [string]$src.Url | Should -Match '^https://'
            $byId[[string]$src.Id] = $src
        }
        $used = @{}
        foreach ($s in @($script:Raw.Stops)) { foreach ($id in @($s.Sources)) { $byId.ContainsKey([string]$id) | Should -BeTrue -Because ('{0} names the source {1}' -f $s.Key, $id); $used[[string]$id] = $true } }
        foreach ($id in $byId.Keys) { $used.ContainsKey($id) | Should -BeTrue -Because ('the source {0} is used by a stop' -f $id) }
        $doc = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\KNOWLEDGE-SOURCES.md'))
        $doc | Should -Match '(?m)^## .*[Ll]earning path'
        foreach ($src in @($script:Raw.Sources)) { $doc.Contains([string]$src.Url) | Should -BeTrue -Because ('{0} is listed in docs\KNOWLEDGE-SOURCES.md' -f $src.Url) }
    }

    It 'the example is the invented company of the demo world; no test or lab name is in any text, and no command of a fix' {
        [string]$script:Raw['Example'] | Should -Be 'Alcyone Orbital Systems'
        foreach ($s in @($script:Raw.Stops)) {
            $t = & $script:AllText $s
            $t | Should -Not -Match '(?i)example\.test|\.example\b'
            $t | Should -Not -Match '(?i)certutil|-Service\b'
            (@($s.Example) -join ' ') | Should -Match 'Alcyone'
        }
    }

    It 'the CRL stop tells the true story: what happened, why, the repair in order, the lasting cure and the emergency setting' {
        $s = @($script:Raw.Stops | Where-Object { $_.Key -eq 'crl' })[0]
        $t = & $script:AllText $s
        [string]$s.Title | Should -Be 'Why a CRL can stop a company'
        foreach ($needle in 'did not start', 'nine seconds', 'checks whether its own certificate was revoked', '0x80092013', 'events 48 and 100', 'stays stopped', 'a day and a half', 'meant to be off for months',
            'no delta CRL', '6 to 12 months', 'calendar', 'web address', 'CRLF_REVCHECK_IGNORE_OFFLINE', 'the same day') { $t.Contains($needle) | Should -BeTrue -Because ('the story says "{0}"' -f $needle) }
        # The fault is the CRL that ran out, never the root that is off.
        $t | Should -Match 'root being off was not the fault'
        # The repair is numbered and in the order that works: the root and a new CRL, the addresses, then the service.
        $repair = @($s.Sections | Where-Object { $_.Numbered })[0]
        $repair | Should -Not -BeNullOrEmpty
        @($repair.Lines).Count | Should -Be 3
        [string]$repair.Lines[0] | Should -Match '(?i)switch the root on.*new CRL'
        [string]$repair.Lines[1] | Should -Match '(?i)every address'
        [string]$repair.Lines[2] | Should -Match '(?i)start Certificate Services'
        # It is the stop with the most to say.
        $longest = @($script:Raw.Stops | Sort-Object { & $script:Words $_ } -Descending)[0]
        [string]$longest.Key | Should -Be 'crl'
    }

    It 'every "Show me" is a command or a page the window has' {
        $cmds = @(Get-MspkiGuiPaletteCommand | ForEach-Object { ([string]$_.Action) -replace '^cmd:', '' })
        $cmds += @(Get-MspkiGuiPalettePage | ForEach-Object { [string]$_.Action })
        foreach ($s in @($script:Raw.Stops)) { $cmds | Should -Contain ([string]$s.Show.Command) -Because $s.Key }
    }
}

Describe 'The learning path of a run (Get-MspkiGuiLearningPath)' {
    It 'without a run every stop uses the example company and says how to see your own PKI' {
        $p = Get-MspkiGuiLearningPath
        $p.Total | Should -Be @($script:Raw.Stops).Count
        $p.FromRun | Should -BeFalse
        foreach ($s in @($p.Stops)) {
            $s.FromRun | Should -BeFalse
            $s.YoursLabel | Should -Be 'In the example company, Alcyone Orbital Systems'
            @($s.Yours).Count | Should -BeGreaterOrEqual 1
            (@($s.Yours) -join ' ') | Should -Match 'Alcyone'
            $s.YoursNote | Should -Be 'No run is on show, so an invented company stands in. Run the health check and this box shows your own PKI.'
            $s.StepText | Should -Be ('Stop {0} of {1}, about 2 minutes' -f $s.Number, $p.Total)
            $s.ShowText | Should -Not -BeNullOrEmpty
            @($s.Sources).Count | Should -BeGreaterOrEqual 1
            foreach ($src in @($s.Sources)) { $src.Url | Should -Match '^https://'; $src.Text | Should -Not -BeNullOrEmpty; $src.AutomationName | Should -Match '^Source: .+ Copies the address\.$' }
        }
    }

    It 'with a run the stops speak about the CAs, the chain and the addresses this run found' {
        $p = Get-MspkiGuiLearningPath -Data $script:Data
        $p.FromRun | Should -BeTrue
        $by = @{}; foreach ($s in @($p.Stops)) { $by[[string]$s.Key] = $s }
        $by.ca.FromRun | Should -BeTrue
        $by.ca.YoursLabel | Should -Be 'In your PKI'
        $by.ca.YoursNote | Should -Be 'From the run on show.'
        $ca = @($by.ca.Yours) -join "`n"
        $ca | Should -Match 'This run found 3 CAs'
        $ca | Should -Match 'Example Root CA: Offline root CA'
        $ca | Should -Match 'Example Issuing CA 01: Enterprise subordinate CA, on ca01\.corp\.example\.test'
        $ca | Should -Not -Match 'Alcyone|Issuer not known'
        $tr = @($by.trust.Yours) -join "`n"
        $tr | Should -Match 'Example Root CA signed itself\. It signed Example Issuing CA 01\.'
        $tr | Should -Match 'Example Issuing CA 02: this run did not read its certificate, so it does not know which CA signed it\.'
        # The addresses are counted from the same objects the map shows.
        $ep = @($script:Data.Graph.Entities | Where-Object { $_.Type -eq 'Endpoint' -and [string]$_.Properties.Kinds -match 'CDP|FreshestCRL|AIA|OCSP' })
        $http = @($ep | Where-Object { [string]$_.Properties.UrlType -eq 'Http' }).Count; $ldap = @($ep | Where-Object { [string]$_.Properties.UrlType -eq 'Ldap' }).Count
        $ep.Count | Should -BeGreaterThan 0
        (@($by.addresses.Yours) -join "`n") | Should -Match ([regex]::Escape(('By kind: {0} over HTTP (web) and {1} over LDAP (Active Directory).' -f $http, $ldap)))
        $by.move.FromRun | Should -BeTrue
        (@($by.move.Yours) -join "`n") | Should -Match 'ca01\.corp\.example\.test'
    }

    It 'a stop for which the run holds nothing says so and lets the example company stand in' {
        $p = Get-MspkiGuiLearningPath -Data $script:Data
        $q = @($p.Stops | Where-Object { $_.Key -eq 'enrol' })[0]
        # The fixture was written before the template matrix existed and lists templates per CA only.
        if (-not $q.FromRun) {
            $q.YoursLabel | Should -Be 'In the example company, Alcyone Orbital Systems'
            $q.YoursNote | Should -Be 'The run on show holds nothing for this stop, so an invented company stands in.'
        }
        # A results file of which nothing could be read: no stop fails, all use the example.
        $empty = Get-MspkiGuiLearningPath -Data ([pscustomobject]@{ RunInfo = $null; Inventory = $null; Findings = @(); Graph = $null })
        @($empty.Stops | Where-Object { $_.FromRun }).Count | Should -Be 0
        @($empty.Stops | ForEach-Object { $_.YoursNote } | Select-Object -Unique) | Should -Be @('The run on show holds nothing for this stop, so an invented company stands in.')
    }

    It 'the CRL stop shows the run''s own sentence about the CRL of an offline root' {
        $now = [datetime]::SpecifyKind([datetime]'2027-01-01T12:00:00', 'Utc')
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ Now = $now } { param($Now) Test-MspkiOfflineRootCrl -RootName 'Example Root CA' -Thumbprint '1A2B3C4D5E6F708192A3B4C5D6E7F80910111213' -ThisUpdate $Now.AddDays(-20) -NextUpdate $Now.AddDays(160) -Now $Now })
        $f.Count | Should -BeGreaterOrEqual 1
        $data = [pscustomobject]@{ RunInfo = $script:Data.RunInfo; Inventory = $script:Data.Inventory; Findings = @($script:Data.Findings) + $f; Graph = $script:Data.Graph }
        $s = @((Get-MspkiGuiLearningPath -Data $data).Stops | Where-Object { $_.Key -eq 'crl' })[0]
        $s.FromRun | Should -BeTrue
        @($s.Yours) | Should -Contain ([string]$f[0].Message)
    }

    It 'keeps the progress: what is done, what comes next, and the line of the card' {
        $keys = @($script:Raw.Stops | ForEach-Object { [string]$_.Key })
        $p0 = Get-MspkiGuiLearningPath
        $p0.DoneCount | Should -Be 0
        $p0.NextKey | Should -Be $keys[0]
        $p0.CardLine | Should -Be 'Seven short stops of about two minutes. Start here if PKI is new to you.'
        $p2 = Get-MspkiGuiLearningPath -Done @($keys[0], $keys[1], 'no-such-stop')
        $p2.DoneCount | Should -Be 2
        $p2.NextKey | Should -Be $keys[2]
        $p2.CardLine | Should -Be ('2 of {0} stops done. Next: {1}.' -f $keys.Count, $p2.Stops[2].Title)
        $p2.Stops[0].Done | Should -BeTrue; $p2.Stops[0].Say | Should -Be ('Stop 1 of {0}: {1}, done' -f $keys.Count, $p2.Stops[0].Title)
        $p2.Stops[2].Done | Should -BeFalse; $p2.Stops[2].Say | Should -Be ('Stop 3 of {0}: {1}, not done yet' -f $keys.Count, $p2.Stops[2].Title)
        # A stop that was skipped stays open, and the next one is the first that is not done.
        (Get-MspkiGuiLearningPath -Done @($keys[0], $keys[2])).NextKey | Should -Be $keys[1]
        $all = Get-MspkiGuiLearningPath -Done $keys
        $all.DoneCount | Should -Be $keys.Count
        $all.CardLine | Should -Be ('All {0} stops done. Open any stop again at any time.' -f $keys.Count)
    }

    It 'the settings keep the stops that are done, in gui-settings.json inside the output folder' {
        $root = Join-Path $TestDrive 'out-settings'
        $s = Read-MspkiGuiSettings -OutputRoot $root
        @($s.LearnDone).Count | Should -Be 0
        $s.LearnDone = @('ca', 'crl')
        Save-MspkiGuiSettings -Settings $s -AllowedRoot $root | Should -BeTrue
        $back = Read-MspkiGuiSettings -OutputRoot $root
        @($back.LearnDone) | Should -Be @('ca', 'crl')
        $back.TourDone | Should -BeFalse
    }

    It 'reads the run and changes nothing in it' {
        $before = ($script:Data.Findings | ConvertTo-Json -Depth 6 -Compress).GetHashCode()
        [void](Get-MspkiGuiLearningPath -Data $script:Data -Done @('ca'))
        ($script:Data.Findings | ConvertTo-Json -Depth 6 -Compress).GetHashCode() | Should -Be $before
    }
}

Describe 'The window: the learning path in Learn' {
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
                # The clipboard of the shared desktop is not touched: the text that would be copied is kept here.
                $script:TestClip = ''
                function Set-MspkiGuiClipboard { param([string]$Text) $script:TestClip = $Text; return $true }
                $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
                $g = $script:MspkiGui; $ui = $g.Ui
                $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.ShowInTaskbar = $false; $win.Show(); [void]$win.Activate()
                Wait-MspkiGuiIdle -Rounds 3
                $r = [ordered]@{}
                $click = { param($b) $b.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); Wait-MspkiGuiIdle -Rounds 3 }
                $below = { param($root) $list = New-Object System.Collections.ArrayList; $stack = New-Object System.Collections.Stack; $stack.Push($root)
                    while ($stack.Count -gt 0) { $n = $stack.Pop(); [void]$list.Add($n); $count = 0; try { $count = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($n) } catch { $count = 0 }
                        for ($i = $count - 1; $i -ge 0; $i--) { $stack.Push([System.Windows.Media.VisualTreeHelper]::GetChild($n, $i)) } }
                    , $list }
                $whole = { param($t) $one = New-Object System.Windows.Controls.TextBlock; $one.Text = $t.Text; $one.FontSize = $t.FontSize; $one.FontFamily = $t.FontFamily; $one.FontWeight = $t.FontWeight; $one.TextWrapping = 'Wrap'; $one.Measure((New-Object System.Windows.Size([math]::Max(1, $t.ActualWidth + 1), 5000))); ($one.DesiredSize.Height -le $t.ActualHeight + 2) }
                # What the panel of the path shows now: its words, what is cut, whether it fits its view.
                $look = { param([string]$key)
                    $g.Window.UpdateLayout()
                    $r[$key + 'Panel'] = [bool]$ui.LearnPathPanel.IsVisible
                    $r[$key + 'Terms'] = [bool]$ui.LearnDetail.IsVisible
                    if (-not $ui.LearnPathPanel.IsVisible) { return }
                    $in = & $below $ui.LearnPathPanel
                    $texts = @($in | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and $_.IsVisible -and [string]$_.Text })
                    $r[$key + 'Words'] = (@($texts | ForEach-Object { [string]$_.Text }) -join ' | ')
                    $r[$key + 'Cut'] = (@($texts | Where-Object { $_.TextWrapping -ne 'NoWrap' -and -not (& $whole $_) } | ForEach-Object { [string]$_.Text }) -join ' | ')
                    $r[$key + 'Trimmed'] = (@($texts | Where-Object { $_.TextWrapping -eq 'NoWrap' -and $_.TextTrimming -ne 'None' } | Where-Object { $_.Measure((New-Object System.Windows.Size(5000, 5000))); $_.DesiredSize.Width -gt $_.ActualWidth + 1 } | ForEach-Object { [string]$_.Text }) -join ' | ')
                    $sv = $ui.LearnDetailScroll
                    $p = $ui.LearnPathPanel.TransformToAncestor($sv).Transform((New-Object System.Windows.Point(0, 0)))
                    $r[$key + 'Fits'] = ($p.X -ge 0 -and $p.X + $ui.LearnPathPanel.ActualWidth -le $sv.ViewportWidth + 1)
                    $r[$key + 'Key'] = [string]$ui.LearnPathPanel.DataContext.Key
                    $r[$key + 'Step'] = [string]$ui.TxtLearnPathStep.Text
                    $wide = @($in | Where-Object { $_ -is [System.Windows.Controls.Button] -and $_.IsVisible } | Where-Object { $q = $_.TransformToAncestor($sv).Transform((New-Object System.Windows.Point(0, 0))); $q.X + $_.ActualWidth -gt $sv.ViewportWidth + 1 })
                    $r[$key + 'ButtonsOut'] = $wide.Count
                }

                # ----- Before the first run -----
                $r.WelcomeLearn = ($ui.ContainsKey('BtnWelcomeLearn') -and $ui.BtnWelcomeLearn.IsVisible)
                if ($r.WelcomeLearn) {
                    $r.WelcomeLearnName = [System.Windows.Automation.AutomationProperties]::GetName($ui.BtnWelcomeLearn); $r.WelcomeLearnTab = [bool]$ui.BtnWelcomeLearn.IsTabStop
                    $row = [System.Windows.Media.VisualTreeHelper]::GetParent($ui.BtnWelcomeLearn)
                    $r.WelcomeRowFits = (($ui.BtnWelcomeLearn.TranslatePoint((New-Object System.Windows.Point(0, 0)), $row).X + $ui.BtnWelcomeLearn.ActualWidth) -le $row.ActualWidth + 1)
                }
                Select-MspkiGuiTab -Index 8; Wait-MspkiGuiIdle -Rounds 3
                # An expert opens Learn and sees what was always there: the terms. The path is one line above the search.
                & $look 'Start'
                $r.CardVisible = [bool]$ui.BtnLearnPath.IsVisible
                $r.CardTab = [bool]$ui.BtnLearnPath.IsTabStop
                $r.CardName = [System.Windows.Automation.AutomationProperties]::GetName($ui.BtnLearnPath)
                $r.CardLine = [string]$ui.TxtLearnPathCard.Text
                $r.CardHeight = [math]::Round($ui.BtnLearnPath.ActualHeight)
                $r.ListStillThere = (@($ui.LearnList.Items).Count -gt 20 -and $ui.LearnList.IsVisible -and $ui.FltLearn.IsVisible)
                & $click $ui.BtnLearnPath
                & $look 'First'
                $r.FirstLabel = [string]$ui.LearnPathPanel.DataContext.YoursLabel
                $r.FirstBack = [bool]$ui.BtnLearnPathBack.IsEnabled
                $r.StepLive = [string][System.Windows.Automation.AutomationProperties]::GetLiveSetting($ui.TxtLearnPathStep)
                $r.PanelName = [System.Windows.Automation.AutomationProperties]::GetName($ui.LearnPathPanel)
                $steps = @((& $below $ui.LearnPathSteps) | Where-Object { $_ -is [System.Windows.Controls.Button] })
                $r.StepButtons = $steps.Count
                $r.StepNames = (@($steps | ForEach-Object { [System.Windows.Automation.AutomationProperties]::GetName($_) }) -join ' | ')
                $r.StepTabs = @($steps | Where-Object { $_.IsTabStop }).Count
                $r.ButtonNames = (@($ui.BtnLearnPathBack, $ui.BtnLearnPathSkip, $ui.BtnLearnPathNext, $ui.BtnLearnPathShow, $ui.BtnLearnPathClose | ForEach-Object { [System.Windows.Automation.AutomationProperties]::GetName($_) }) -join ' | ')
                $r.ButtonTabs = @($ui.BtnLearnPathSkip, $ui.BtnLearnPathNext, $ui.BtnLearnPathShow, $ui.BtnLearnPathClose | Where-Object { $_.IsTabStop }).Count
                # "Done, next" keeps the stop as done; "Skip" does not; "Back" goes back.
                & $click $ui.BtnLearnPathNext
                & $look 'Second'
                $r.DoneAfterNext = (@($g.Settings.LearnDone) -join ',')
                $r.SettingsSaved = $(if (Test-Path -LiteralPath (Join-Path $outRoot 'gui-settings.json')) { [IO.File]::ReadAllText((Join-Path $outRoot 'gui-settings.json')) } else { '' })
                $r.FocusAfterNext = [string]([System.Windows.Input.Keyboard]::FocusedElement).Name
                & $click $ui.BtnLearnPathSkip
                & $look 'Third'
                $r.DoneAfterSkip = (@($g.Settings.LearnDone) -join ',')
                & $click $ui.BtnLearnPathBack
                $r.KeyAfterBack = [string]$ui.LearnPathPanel.DataContext.Key
                # A stop is opened by its number.
                $steps = @((& $below $ui.LearnPathSteps) | Where-Object { $_ -is [System.Windows.Controls.Button] })
                $crl = @($steps | Where-Object { [string]$_.Tag -eq 'crl' })[0]
                if ($null -ne $crl) { & $click $crl }
                & $look 'Crl'
                $r.CardLineInProgress = [string]$ui.TxtLearnPathCard.Text
                # A source copies its address.
                $srcBtn = @((& $below $ui.LearnPathSources) | Where-Object { $_ -is [System.Windows.Controls.Button] })[0]
                $r.SourceButton = ($null -ne $srcBtn)
                if ($null -ne $srcBtn) { $script:TestClip = ''; & $click $srcBtn; $r.SourceCopied = [string]$script:TestClip; $r.SourceName = [System.Windows.Automation.AutomationProperties]::GetName($srcBtn) }
                # The smallest window and the two other themes: nothing of the longest stop is cut.
                $win.Width = $win.MinWidth; $win.Height = $win.MinHeight; Wait-MspkiGuiIdle -Rounds 4
                & $look 'MinCrl'
                foreach ($theme in 'Dark', 'Contrast') {
                    try { if ($theme -eq 'Dark') { Set-MspkiGuiTheme -Mode Dark } else { Set-MspkiGuiPalette -Window $g.Window -Theme 'HighContrast' } } catch { $r[$theme + 'Error'] = $_.Exception.Message }
                    Wait-MspkiGuiIdle -Rounds 3
                    & $look ($theme + 'Crl')
                }
                try { Set-MspkiGuiTheme -Mode Light } catch { $null = $_ }
                $win.Width = 1360; $win.Height = 860; Wait-MspkiGuiIdle -Rounds 4
                # Choosing a term brings the terms back: the path never stands in the way.
                $ui.LearnList.SelectedIndex = 3; Wait-MspkiGuiIdle -Rounds 3
                & $look 'Term'
                # The welcome card opens the path too.
                Select-MspkiGuiTab -Index 0; Wait-MspkiGuiIdle -Rounds 2
                if ($r.WelcomeLearn) { & $click $ui.BtnWelcomeLearn }
                $r.WelcomeOpensLearn = ($ui.Tabs.SelectedItem -eq $ui.TabLearn)
                & $look 'FromWelcome'
                $r.FromWelcomeNext = [string]$ui.LearnPathPanel.DataContext.Key

                # ----- With a run on show -----
                $d = Read-MspkiGuiResults -Path $run
                $g.MapSync = $true
                Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $run); ResultsPath = $run; ReportPath = ''; LogPath = '' })
                [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 4
                # The "New here?" note offers both ways in, on one line.
                Select-MspkiGuiTab -Index 0; Wait-MspkiGuiIdle -Rounds 3
                $note = @($ui.HeadNotes.Children | Where-Object { $null -ne $_.Tag -and [string]$_.Tag.Kind -eq 'Tour' })[0]
                $r.Note = ($null -ne $note)
                if ($null -ne $note) {
                    $parts = & $below $note
                    $r.NoteLinks = (@($parts | Where-Object { $_ -is [System.Windows.Controls.Button] -and $_.Content -is [string] -and [string]$_.Content } | ForEach-Object { [string]$_.Content }) -join ' | ')
                    $r.NoteText = (@($parts | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and [string]$_.Text -and $_.FontFamily.Source -notmatch 'MDL2|Fluent' } | ForEach-Object { [string]$_.Text }) -join ' | ')
                    $r.NoteHeight = [math]::Round($note.ActualHeight)
                    $win.Width = $win.MinWidth; $win.Height = $win.MinHeight; Wait-MspkiGuiIdle -Rounds 4
                    $notes = $ui.HeadNotes
                    $top = [System.Windows.Media.VisualTreeHelper]::GetParent($notes); while ($null -ne $top -and $top -isnot [System.Windows.Controls.ScrollViewer]) { $top = [System.Windows.Media.VisualTreeHelper]::GetParent($top) }
                    $np = $note.TransformToAncestor($top).Transform((New-Object System.Windows.Point(0, 0)))
                    $r.NoteMinHeight = [math]::Round($note.ActualHeight)
                    $r.NoteMinInside = ($np.X -ge 0 -and $np.X + $note.ActualWidth -le $top.ViewportWidth + 1)
                    $r.NoteMinTrimmed = @($parts | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and $_.IsVisible -and $_.TextTrimming -ne 'None' } | Where-Object { $_.Measure((New-Object System.Windows.Size(5000, 5000))); $_.DesiredSize.Width -gt $_.ActualWidth + 1 }).Count
                    $win.Width = 1360; $win.Height = 860; Wait-MspkiGuiIdle -Rounds 4
                    $link = @($parts | Where-Object { $_ -is [System.Windows.Controls.Button] -and [string]$_.Content -eq 'Learning path' })[0]
                    if ($null -ne $link) { & $click $link }
                    $r.NoteOpensPath = ($ui.Tabs.SelectedItem -eq $ui.TabLearn -and $ui.LearnPathPanel.IsVisible)
                }
                Invoke-MspkiGuiCommand -Name 'learnpath'; Wait-MspkiGuiIdle -Rounds 3
                $r.PaletteOpens = ($ui.Tabs.SelectedItem -eq $ui.TabLearn -and $ui.LearnPathPanel.IsVisible)
                $steps = @((& $below $ui.LearnPathSteps) | Where-Object { $_ -is [System.Windows.Controls.Button] })
                & $click $steps[0]
                & $look 'Run'
                $r.RunLabel = [string]$ui.LearnPathPanel.DataContext.YoursLabel
                $r.RunYours = (@($ui.LearnPathPanel.DataContext.Yours) -join ' | ')
                # "Show me" goes to the real thing: the CA hierarchy of this run.
                & $click $ui.BtnLearnPathShow
                $r.ShowTab = [string]$ui.Tabs.SelectedItem.Name
                # The rest of the path, to the end: the last stop says "Done", and then the terms are back.
                Invoke-MspkiGuiCommand -Name 'learnpath'; Wait-MspkiGuiIdle -Rounds 3
                $steps = @((& $below $ui.LearnPathSteps) | Where-Object { $_ -is [System.Windows.Controls.Button] })
                & $click $steps[$steps.Count - 1]
                $r.LastNextText = [string]$ui.TxtLearnPathNext.Text
                $r.LastSkip = [bool]$ui.BtnLearnPathSkip.IsVisible
                foreach ($k in @($g.LearnPath.Stops | ForEach-Object { [string]$_.Key })) { if (@($g.Settings.LearnDone) -notcontains $k) { $g.Settings.LearnDone = @($g.Settings.LearnDone) + $k } }
                $g.Settings.LearnDone = @($g.Settings.LearnDone | Where-Object { $_ -ne [string]$g.LearnPath.Stops[-1].Key })
                & $click $ui.BtnLearnPathNext
                & $look 'End'
                $r.EndCardLine = [string]$ui.TxtLearnPathCard.Text
                $r.EndDone = @($g.Settings.LearnDone).Count
                $r.Total = @($g.LearnPath.Stops).Count
                $win.Close()
                [pscustomobject]$r
            })[-1]
    }

    It 'the welcome card offers the learning path beside Run and Open, and it opens the first stop that is not done' {
        $script:W.WelcomeLearn | Should -BeTrue
        $script:W.WelcomeLearnName | Should -Be 'New to PKI? Open the learning path'
        $script:W.WelcomeLearnTab | Should -BeTrue
        $script:W.WelcomeRowFits | Should -BeTrue
        $script:W.WelcomeOpensLearn | Should -BeTrue
        $script:W.FromWelcomePanel | Should -BeTrue
        # Stop 1 was done and stop 2 skipped before: the path goes on with the first open stop.
        $script:W.FromWelcomeNext | Should -Be @($script:Raw.Stops)[1].Key
    }

    It 'an expert who opens Learn sees the terms as before; the path is one line above the search' {
        $script:W.StartPanel | Should -BeFalse
        $script:W.StartTerms | Should -BeTrue
        $script:W.ListStillThere | Should -BeTrue
        $script:W.CardVisible | Should -BeTrue
        $script:W.CardTab | Should -BeTrue
        $script:W.CardHeight | Should -BeLessOrEqual 72
        $script:W.CardLine | Should -Be 'Seven short stops of about two minutes. Start here if PKI is new to you.'
        $script:W.CardName | Should -Be 'Learning path. Seven short stops of about two minutes. Start here if PKI is new to you.'
    }

    It 'opens on the first stop, built from the example company while no run is on show' {
        $script:W.FirstPanel | Should -BeTrue
        $script:W.FirstTerms | Should -BeFalse
        $script:W.FirstKey | Should -Be 'ca'
        $script:W.FirstStep | Should -Be ('Stop 1 of {0}, about 2 minutes' -f @($script:Raw.Stops).Count)
        $script:W.FirstLabel | Should -Be 'In the example company, Alcyone Orbital Systems'
        $script:W.FirstWords | Should -Match 'What a CA is'
        $script:W.FirstWords | Should -Match 'Remember'
        $script:W.FirstBack | Should -BeFalse
    }

    It 'every control has a name and can be reached with Tab; the stop on show is announced' {
        $script:W.StepButtons | Should -Be @($script:Raw.Stops).Count
        $script:W.StepTabs | Should -Be @($script:Raw.Stops).Count
        $script:W.StepNames | Should -Match ('^Stop 1 of {0}: What a CA is, not done yet \| Stop 2 of' -f @($script:Raw.Stops).Count)
        $script:W.ButtonNames | Should -Be 'Back to the stop before | Skip this stop | Done, next stop | Show me the CAs of this PKI | Close the learning path and show the terms'
        $script:W.ButtonTabs | Should -Be 4
        $script:W.StepLive | Should -Be 'Polite'
        $script:W.PanelName | Should -Match '^Learning path, stop 1 of \d: What a CA is$'
    }

    It '"Done, next" keeps the stop as done in the settings; "Skip" does not; "Back" goes back' {
        $script:W.SecondKey | Should -Be @($script:Raw.Stops)[1].Key
        $script:W.DoneAfterNext | Should -Be 'ca'
        $script:W.SettingsSaved | Should -Match '"LearnDone"'
        $script:W.SettingsSaved | Should -Match '"ca"'
        $script:W.FocusAfterNext | Should -Be 'BtnLearnPathNext'
        $script:W.ThirdKey | Should -Be @($script:Raw.Stops)[2].Key
        $script:W.DoneAfterSkip | Should -Be 'ca'
        $script:W.KeyAfterBack | Should -Be @($script:Raw.Stops)[1].Key
        $script:W.CardLineInProgress | Should -Be ('1 of {0} stops done. Next: {1}.' -f @($script:Raw.Stops).Count, @($script:Raw.Stops)[1].Title)
    }

    It 'the CRL stop shows all of its story: nothing is cut at the start size, at the smallest size, in dark or in high contrast' {
        $script:W.CrlKey | Should -Be 'crl'
        $script:W.CrlWords | Should -Match '0x80092013'
        $script:W.CrlWords | Should -Match 'Only in an emergency'
        foreach ($k in 'Crl', 'MinCrl', 'DarkCrl', 'ContrastCrl', 'First', 'Second', 'Run') {
            $script:W.($k + 'Panel') | Should -BeTrue -Because $k
            $script:W.($k + 'Cut') | Should -BeNullOrEmpty -Because $k
            $script:W.($k + 'Trimmed') | Should -BeNullOrEmpty -Because $k
            $script:W.($k + 'Fits') | Should -BeTrue -Because $k
            $script:W.($k + 'ButtonsOut') | Should -Be 0 -Because $k
        }
        $script:W.PSObject.Properties['DarkError'] | Should -BeNullOrEmpty
        $script:W.PSObject.Properties['ContrastError'] | Should -BeNullOrEmpty
    }

    It 'a source copies its address and says so in its name' {
        $script:W.SourceButton | Should -BeTrue
        $script:W.SourceCopied | Should -Match '^https://'
        $script:W.SourceName | Should -Match '^Source: .+ Copies the address\.$'
    }

    It 'choosing a term brings the terms back' {
        $script:W.TermPanel | Should -BeFalse
        $script:W.TermTerms | Should -BeTrue
    }

    It 'the "New here?" note offers the tour and the learning path, on one line also at the smallest size' {
        $script:W.Note | Should -BeTrue
        $script:W.NoteLinks | Should -Be 'Take the tour | Learning path'
        # The words of the note in reading order (the two links are words too).
        $script:W.NoteText | Should -Be 'New here? | Five short stops show you around. | Take the tour | Learning path'
        $script:W.NoteHeight | Should -Be 24
        $script:W.NoteMinHeight | Should -Be 24
        $script:W.NoteMinInside | Should -BeTrue
        $script:W.NoteMinTrimmed | Should -Be 0
        $script:W.NoteOpensPath | Should -BeTrue
    }

    It 'with a run on show the stops speak about this PKI, and "Show me" opens the real thing' {
        $script:W.PaletteOpens | Should -BeTrue
        $script:W.RunKey | Should -Be 'ca'
        $script:W.RunLabel | Should -Be 'In your PKI'
        $script:W.RunYours | Should -Match 'Example Issuing CA 01'
        $script:W.RunYours | Should -Not -Match 'Alcyone'
        $script:W.ShowTab | Should -Be 'TabPki'
    }

    It 'the last stop ends the path: every stop is done, the terms are back and the card says so' {
        $script:W.LastNextText | Should -Be 'Done'
        $script:W.LastSkip | Should -BeFalse
        $script:W.EndDone | Should -Be $script:W.Total
        $script:W.EndPanel | Should -BeFalse
        $script:W.EndTerms | Should -BeTrue
        $script:W.EndCardLine | Should -Be ('All {0} stops done. Open any stop again at any time.' -f $script:W.Total)
    }
}
