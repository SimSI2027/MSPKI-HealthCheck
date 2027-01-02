# GUI-10, moment 1 (docs\GUI-10.md): "Several causes fit" is the most helpful moment of the product, and "This run found the cause" is told
# apart from it in one second without colour alone. One shape (Get-MspkiDiagnosisGuide) for the details pane, the copied text and the
# report. Words and layout only: these tests also prove that the engine's conclusion, ranking and evidence are not touched.
# Findings are built with the product's own functions (New-MspkiFinding, Get-MspkiFindingDiagnosis); example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:GuiFolder 'GuiModel.ps1'); . (Join-Path $script:GuiFolder 'GuiView.ps1')
    $script:Kb = InModuleScope MspkiHealthCheck { Get-MspkiDiagnosisKnowledge }
    $script:F = { param([hashtable]$P) InModuleScope MspkiHealthCheck -Parameters @{ P = $P } { param($P)
            $d = @{ Category = 'CDP'; Target = 'Example-Sub-CA'; Status = 'Fail'; StatusCode = 'HTTP_404'; Sources = @('Test'); Message = 'm'; Confidence = 'Confirmed' }; foreach ($k in $P.Keys) { $d[$k] = $P[$k] }
            New-MspkiFinding @d } }
    $script:D = { param([hashtable]$P) Get-MspkiFindingDiagnosis -Finding (& $script:F $P) -Recompute }
    # The four answers a run can give, each from a finding with a real shape (the same ones tests\Fix5.FirstCause.Tests.ps1 uses).
    $script:Open = & $script:D @{ StatusCode = 'TIMEOUT'; Message = 'The address did not answer.' }
    $script:OpenOut = & $script:D @{ StatusCode = 'DNS_FAIL'; Message = 'pki.example.test does not resolve.'; Evidence = @('Linked: the DNS servers of this forest, asked directly, say that the name pki.example.test does not exist (DNS answered "no such name").') }
    $script:Known = & $script:D @{ StatusCode = 'DNS_FAIL'; Message = 'pki.example.test does not resolve.'; Evidence = @('Linked: the DNS servers of this forest, asked directly, resolve the name pki.example.test: only this computer cannot.') }
    $script:Two = & $script:D @{ Category = 'CDP'; StatusCode = 'RETRIEVAL_ORDER'; Message = 'None of the 2 CDP URLs of Example-Sub-CA works.'; Evidence = @('Linked: the address in place 1 fails because of its own finding F0001 (OBJECT_EXPIRED)', 'Linked: the address in place 2 fails because of its own finding F0002 (TIMEOUT)') }
    $script:Fixture = Join-Path $script:FixturePath 'demo-results-v2.json'
    $script:Data = Read-MspkiGuiResults -Path $script:Fixture
    $script:Need = @($script:Data.Findings | Where-Object { $null -ne $_ -and [string]$_.Status -in @('Critical', 'Fail', 'Error', 'Warning') })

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
    $script:Out = Join-Path $TestDrive 'out'
    $script:Run = Join-Path $script:Out 'run-now\results.json'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $script:Run)); [IO.File]::Copy($script:Fixture, $script:Run, $true)
    # One finding of each kind from the fixture, by the engine's own conclusion.
    $script:IdOpen = ''; $script:IdFound = ''
    foreach ($f in $script:Need) {
        $dg = Get-MspkiFindingDiagnosis -Finding $f
        if ($null -eq $dg -or $null -eq $dg.PSObject.Properties['Conclusion']) { continue }
        if (-not $script:IdOpen -and [string]$dg.Conclusion -eq 'SeveralFit' -and [string]$dg.QuickLook) { $script:IdOpen = [string]$f.Id }
        if (-not $script:IdFound -and [string]$dg.Conclusion -eq 'Known') { $script:IdFound = [string]$f.Id }
    }

    $script:W = (Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $script:Run, $script:Out, $script:IdOpen, $script:IdFound) -Script {
            param($folder, $module, $run, $outRoot, $idOpen, $idFound)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param([string]$Text, [string]$Title, [string]$Icon) }
            # The clipboard of the shared desktop is not touched: the text that would be copied is kept here.
            $script:TestClip = ''
            function Set-MspkiGuiClipboard { param([string]$Text) $script:TestClip = $Text; return $true }
            function Show-MspkiGuiCopiedMark { }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.ShowInTaskbar = $false; $win.Show(); [void]$win.Activate()
            Wait-MspkiGuiIdle -Rounds 3
            $r = [ordered]@{}
            $d = Read-MspkiGuiResults -Path $run
            $g.MapSync = $true
            Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $run); ResultsPath = $run; ReportPath = ''; LogPath = '' })
            [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 4
            # Every visual below an element, and the ones with a tag.
            $below = { param($root) $list = New-Object System.Collections.ArrayList; $stack = New-Object System.Collections.Stack; $stack.Push($root)
                while ($stack.Count -gt 0) { $n = $stack.Pop(); [void]$list.Add($n); $count = 0; try { $count = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($n) } catch { $count = 0 }
                    for ($i = $count - 1; $i -ge 0; $i--) { $stack.Push([System.Windows.Media.VisualTreeHelper]::GetChild($n, $i)) } }
                , $list }
            # Whether a wrapping text shows all of its lines (one pixel of width is allowed for: a text as wide as its words has a rounded width).
            $whole = { param($t) $one = New-Object System.Windows.Controls.TextBlock; $one.Text = $t.Text; $one.FontSize = $t.FontSize; $one.FontFamily = $t.FontFamily; $one.FontWeight = $t.FontWeight; $one.TextWrapping = 'Wrap'; $one.Measure((New-Object System.Windows.Size([math]::Max(1, $t.ActualWidth + 1), 5000))); ($one.DesiredSize.Height -le $t.ActualHeight + 2) }
            $look = { param([string]$id, [string]$key)
                Show-MspkiGuiFinding -Id $id -ToCauses; Wait-MspkiGuiIdle -Rounds 4
                $all = & $below $ui.FindingHost
                $card = @($all | Where-Object { $_ -is [System.Windows.FrameworkElement] -and [string]$_.Tag -eq 'CauseGuide' })[0]
                $r[$key + 'Card'] = ($null -ne $card -and $card.IsVisible)
                if ($null -eq $card -or -not $card.IsVisible) { return }
                $in = & $below $card
                $texts = @($in | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and $_.IsVisible -and [string]$_.Text })
                $r[$key + 'Words'] = (@($texts | ForEach-Object { [string]$_.Text }) -join ' | ')
                $r[$key + 'Cut'] = (@($texts | Where-Object { $_.TextWrapping -ne 'NoWrap' -and -not (& $whole $_) } | ForEach-Object { [string]$_.Text }) -join ' | ')
                $r[$key + 'Dashed'] = [bool](@($in | Where-Object { $_ -is [System.Windows.FrameworkElement] -and [string]$_.Tag -eq 'GuideOpenFrame' -and $_.IsVisible }).Count)
                $r[$key + 'Bar'] = [bool](@($in | Where-Object { $_ -is [System.Windows.FrameworkElement] -and [string]$_.Tag -eq 'GuideFoundBar' -and $_.IsVisible }).Count)
                $glyph = @($in | Where-Object { $_ -is [System.Windows.FrameworkElement] -and [string]$_.Tag -eq 'GuideMarkGlyph' })[0]
                $r[$key + 'Glyph'] = $(if ($null -ne $glyph) { [int][char]([string]$glyph.Text)[0] } else { 0 })
                $r[$key + 'Name'] = [System.Windows.Automation.AutomationProperties]::GetName($card)
                $btn = @($in | Where-Object { $_ -is [System.Windows.Controls.Button] -and [string]$_.Tag -eq 'copylook:' -and $_.IsVisible })[0]
                $r[$key + 'CopyButton'] = ($null -ne $btn)
                if ($null -ne $btn) { $r[$key + 'CopyName'] = [System.Windows.Automation.AutomationProperties]::GetName($btn); $r[$key + 'CopyTab'] = [bool]$btn.IsTabStop }
                # Where the card is in the pane: at the top after "open at the causes", and inside its width.
                $sv = [System.Windows.Media.VisualTreeHelper]::GetParent($card)
                while ($null -ne $sv -and $sv -isnot [System.Windows.Controls.ScrollViewer]) { $sv = [System.Windows.Media.VisualTreeHelper]::GetParent($sv) }
                if ($null -ne $sv) {
                    $p = $card.TransformToAncestor($sv).Transform((New-Object System.Windows.Point(0, 0)))
                    $r[$key + 'Top'] = [math]::Round($p.Y); $r[$key + 'Fits'] = ($p.X -ge 0 -and $p.X + $card.ActualWidth -le $sv.ViewportWidth + 1)
                }
                # The list of causes is still there, below the card.
                $list = @($all | Where-Object { $_ -is [System.Windows.Controls.ItemsControl] -and [string]$_.Tag -eq 'CauseCards' })[0]
                $r[$key + 'ListBelow'] = ($null -ne $list -and $null -ne $sv -and $list.IsVisible -and $list.TransformToAncestor($sv).Transform((New-Object System.Windows.Point(0, 0))).Y -ge ($card.TransformToAncestor($sv).Transform((New-Object System.Windows.Point(0, 0))).Y + $card.ActualHeight))
                $r[$key + 'Causes'] = $(if ($null -ne $list) { @($list.ItemsSource).Count } else { 0 })
            }
            & $look $idOpen 'Open'
            $script:TestClip = ''; Invoke-MspkiGuiPaneCommand -HostName 'FindingHost' -Tag 'copylook:'; $r.OpenCopied = [string]$script:TestClip
            $r.OpenLook = [string]$ui.FindingHost.Content.DiagGuide.Look
            & $look $idFound 'Found'
            # The smallest window and the two other themes: nothing of the card is cut, and the two shapes stay.
            $win.Width = $win.MinWidth; $win.Height = $win.MinHeight; Wait-MspkiGuiIdle -Rounds 4
            & $look $idOpen 'MinOpen'
            foreach ($theme in 'Dark', 'Contrast') {
                try { if ($theme -eq 'Dark') { Set-MspkiGuiTheme -Mode Dark } else { Set-MspkiGuiPalette -Window $g.Window -Theme 'HighContrast' } } catch { $r[$theme + 'Error'] = $_.Exception.Message }
                Wait-MspkiGuiIdle -Rounds 3
                & $look $idOpen ($theme + 'Open'); & $look $idFound ($theme + 'Found')
            }
            $win.Close()
            [pscustomobject]$r
        })[-1]
}

Describe 'The answer of a diagnosis, laid out (Get-MspkiDiagnosisGuide)' {
    It 'several causes fit: what fits, the one quick look, what each result of the look means, and what to do then' {
        $g = Get-MspkiDiagnosisGuide -Diagnosis $script:Open
        $g.State | Should -Be 'SeveralFit'; $g.Decided | Should -BeFalse
        $g.Mark | Should -Be 'Not decided yet'
        $g.Heading | Should -Be 'Several causes fit: one quick look decides'
        $g.Lead | Should -Match 'fits each of them'
        @($g.Fits).Count | Should -Be @($script:Open.Causes).Count; @($g.Fits).Count | Should -BeGreaterThan 1
        @($g.Found).Count | Should -Be 0
        $g.Look | Should -Be ([string]$script:Open.QuickLook); $g.LookLabel | Should -Be 'The one quick look'
        @($g.Outcomes).Count | Should -BeGreaterThan 1
        $g.Then | Should -Match '^What to do then: open the cause the look points to'
        $g.Text | Should -Not -Match 'found the cause'
    }
    It 'what each result of the look means is the evidence table''s own text for that cause, never a new claim' {
        $g = Get-MspkiDiagnosisGuide -Diagnosis $script:Open
        $row = $script:Kb.Evidence[[string]$script:Open.Topic]
        foreach ($o in @($g.Outcomes)) {
            $cause = @($script:Open.Causes | Where-Object { [int]$_.Rank -eq [int]$o.Rank })[0]
            $o.If | Should -Be ([string]@($row[[string]$cause.Id])[0])
            $o.Then | Should -Be ('Cause {0}: {1}' -f $cause.Rank, $cause.Cause)
        }
    }
    It 'a cause this run ruled out is named with the evidence that ruled it out, and is no longer a result of the look' {
        $g = Get-MspkiDiagnosisGuide -Diagnosis $script:OpenOut
        $g.State | Should -Be 'SeveralFit'
        @($g.RuledOut).Count | Should -Be 1
        $out = @($script:OpenOut.Causes | Where-Object { $_.Likelihood -eq 'Ruled out' })[0]
        $g.RuledOut[0].Cause | Should -Be ([string]$out.Cause)
        $g.RuledOut[0].By | Should -Not -BeNullOrEmpty; $g.RuledOut[0].By | Should -Not -Match '^ruled out by this run'
        $g.Lead | Should -Match 'this run ruled out 1 more'
        @($g.Outcomes | Where-Object { [int]$_.Rank -eq [int]$out.Rank }).Count | Should -Be 0
        @($g.Fits | Where-Object { [int]$_.Rank -eq [int]$out.Rank }).Count | Should -Be 0
        $g.Text | Should -Match 'Ruled out by this run:'
    }
    It 'the cause was found: another word, the evidence that proves it, and no look to take' {
        $g = Get-MspkiDiagnosisGuide -Diagnosis $script:Known
        $g.State | Should -Be 'Found'; $g.Decided | Should -BeTrue
        $g.Mark | Should -Be 'Cause found'; $g.Heading | Should -Be 'This run found the cause'
        @($g.Found).Count | Should -Be 1; $g.Found[0].Cause | Should -Be ([string]$script:Known.Causes[0].Cause)
        @($g.Found[0].Evidence).Count | Should -BeGreaterThan 0
        $g.Look | Should -BeNullOrEmpty; @($g.Outcomes).Count | Should -Be 0
        $g.Then | Should -Match '^What to do: the fix is under cause 1 below'
        $g.Text | Should -Not -Match 'Several causes fit|quick look'
    }
    It 'evidence for two causes: both are named as proven, neither is "the" cause' {
        $g = Get-MspkiDiagnosisGuide -Diagnosis $script:Two
        $g.State | Should -Be 'SeveralFound'; $g.Decided | Should -BeTrue
        $g.Mark | Should -Be 'Causes found'; $g.Heading | Should -Be 'This run found evidence for 2 causes'
        @($g.Found).Count | Should -Be 2
    }
    It 'the word for "found" and the word for "not found" are never the same, whatever the answer' {
        $marks = @{}
        foreach ($c in 'Known', 'SeveralSeen', 'OneLeft', 'Usual', 'SeveralFit') {
            $d = $script:Open | Select-Object -Property *; $d.Conclusion = $c
            $g = Get-MspkiDiagnosisGuide -Diagnosis $d
            $marks[$c] = $g.Mark; $g.Decided | Should -Be ($c -in @('Known', 'SeveralSeen')) -Because $c
            if (-not $g.Decided) { $g.Mark | Should -Match '^Not ' -Because $c } else { $g.Mark | Should -Match 'found$' -Because $c }
        }
    }
    It 'a results file of an older version (no conclusion) has no guide, and nothing in a diagnosis is changed by building one' {
        $old = $script:Open | Select-Object -Property * -ExcludeProperty Conclusion, QuickLook
        Get-MspkiDiagnosisGuide -Diagnosis $old | Should -BeNullOrEmpty
        Get-MspkiDiagnosisGuide -Diagnosis $null | Should -BeNullOrEmpty
        foreach ($d in $script:Open, $script:OpenOut, $script:Known, $script:Two) {
            $before = $d | ConvertTo-Json -Depth 8
            $null = Get-MspkiDiagnosisGuide -Diagnosis $d
            ($d | ConvertTo-Json -Depth 8) | Should -Be $before
        }
    }
    It 'every finding of the example run that needs attention gets a guide that agrees with the engine''s conclusion and loses no cause' {
        $script:Need.Count | Should -BeGreaterThan 4
        $states = @{ Known = 'Found'; SeveralSeen = 'SeveralFound'; OneLeft = 'OneLeft'; Usual = 'Usual'; SeveralFit = 'SeveralFit' }
        foreach ($f in $script:Need) {
            $d = Get-MspkiFindingDiagnosis -Finding $f
            if ($null -eq $d) { continue }
            $g = Get-MspkiDiagnosisGuide -Diagnosis $d
            $g | Should -Not -BeNullOrEmpty -Because $f.Id
            $g.State | Should -Be $states[[string]$d.Conclusion] -Because $f.Id
            (@($g.Found).Count + @($g.Fits).Count + @($g.RuledOut).Count) | Should -Be @($d.Causes).Count -Because $f.Id
            if (-not $g.Decided -and [string]$d.QuickLook) { $g.Look | Should -Be ([string]$d.QuickLook).Trim() -Because $f.Id }
            $g.Text | Should -Not -Match '\bD\d{2,3}\b|FIX-\d|GUI-\d|ROADMAP' -Because $f.Id
        }
    }
}

Describe 'The details pane and the copied text use the guide' {
    It 'the view of a finding carries the guide, with a sign and a word of its own for each of the two answers' {
        $vo = ConvertTo-MspkiGuiDiagnosisView -Diagnosis $script:Open
        $vf = ConvertTo-MspkiGuiDiagnosisView -Diagnosis $script:Known
        $vo.Guide.Shown | Should -BeTrue; $vf.Guide.Shown | Should -BeTrue
        $vo.Guide.Decided | Should -BeFalse; $vo.Guide.Open | Should -BeTrue
        $vf.Guide.Decided | Should -BeTrue; $vf.Guide.Open | Should -BeFalse
        $vo.Guide.Mark | Should -Be 'Not decided yet'; $vf.Guide.Mark | Should -Be 'Cause found'
        $vo.Guide.MarkGlyph | Should -Not -Be $vf.Guide.MarkGlyph
        $vo.Guide.Say | Should -Match '^Not decided yet\. Several causes fit: one quick look decides\.'
        $vf.Guide.Say | Should -Match '^Cause found\. This run found the cause\.'
        # The heading of the list is the engine's conclusion, as before.
        $vo.CausesHeading | Should -Be 'Several causes fit'; $vf.CausesHeading | Should -Be 'This run found the cause'
    }
    It 'a results file of an older version shows the earlier two lines instead of a card' {
        $old = $script:Open | Select-Object -Property * -ExcludeProperty Conclusion, QuickLook
        $v = ConvertTo-MspkiGuiDiagnosisView -Diagnosis $old
        $v.Guide.Shown | Should -BeFalse; $v.CausesHeading | Should -Be 'Probable causes'
    }
    It 'the copied text says the same as the pane, before the causes one by one' {
        $v = ConvertTo-MspkiGuiDiagnosisView -Diagnosis $script:OpenOut
        $g = Get-MspkiDiagnosisGuide -Diagnosis $script:OpenOut
        $v.CopyText.Contains($g.Text) | Should -BeTrue
        $v.CopyText.IndexOf('What the look tells you:') | Should -BeLessThan $v.CopyText.IndexOf('How to confirm (read-only):')
        $v.CopyText | Should -Match 'The causes, one by one:'
    }
}

Describe 'The report shows the same' {
    BeforeAll {
        $script:Html = { param($d) InModuleScope MspkiHealthCheck -Parameters @{ D = $d } { param($D) New-MspkiHtmlDiagnosis -Diagnosis $D } }
    }
    It 'several causes fit: the word, the look, what each result means and what to do then, before the list of causes' {
        $h = & $script:Html $script:OpenOut
        $g = Get-MspkiDiagnosisGuide -Diagnosis $script:OpenOut
        $h | Should -Match 'class="dgg dgg-open"'
        $h | Should -Match '<span class="dggm">[^<]*Not decided yet</span>'
        $enc = { param($t) [System.Net.WebUtility]::HtmlEncode([string]$t) }
        foreach ($part in @($g.Heading, $g.Look, $g.Then, $g.RuledOut[0].Cause, 'What the look tells you')) { $h.Contains((& $enc $part)) | Should -BeTrue -Because $part }
        $h.IndexOf('class="dgg') | Should -BeLessThan $h.IndexOf('<ol class="dgc">')
        $h.IndexOf('Several causes fit') | Should -BeLessThan $h.IndexOf('<li>')
    }
    It 'the cause was found: another class and another word, and no look' {
        $h = & $script:Html $script:Known
        $h | Should -Match 'class="dgg dgg-found"'
        $h | Should -Match '<span class="dggm">[^<]*Cause found</span>'
        $h | Should -Not -Match 'quick look'
    }
    It 'the two answers differ in the report by more than colour: a sign and a frame of their own (the style sheet)' {
        $css = InModuleScope MspkiHealthCheck { Get-MspkiReportCss }
        $css | Should -Match '\.dgg-open\{[^}]*border:[^}]*dashed'
        $css | Should -Match '\.dgg-found\{[^}]*border-left:'
        (& $script:Html $script:Open) | Should -Match '<span class="dggm">\?'
        (& $script:Html $script:Known) | Should -Match '<span class="dggm">&#10003;'
    }
    It 'a diagnosis without a conclusion (an older or edited results file) still gets its earlier line, never an error' {
        $old = $script:Open | Select-Object -Property * -ExcludeProperty Conclusion, QuickLook
        $h = & $script:Html $old
        $h | Should -Not -Match 'class="dgg'
        $h | Should -Match '<p class="dgb">'
    }
}

Describe 'The window: the card in the details pane' {
    It 'the example run has a finding of each kind to look at' {
        $script:IdOpen | Should -Not -BeNullOrEmpty; $script:IdFound | Should -Not -BeNullOrEmpty
    }
    It 'several causes fit: the card is at the top of the pane with its word, the look and what to do then' {
        $script:W.OpenCard | Should -BeTrue
        $script:W.OpenWords | Should -Match 'Not decided yet'
        $script:W.OpenWords | Should -Match 'Several causes fit: one quick look decides'
        $script:W.OpenWords | Should -Match 'What fits'
        $script:W.OpenWords | Should -Match 'The one quick look'
        $script:W.OpenWords | Should -Match 'What to do then'
        $script:W.OpenTop | Should -BeGreaterOrEqual 0; $script:W.OpenTop | Should -BeLessThan 80
        $script:W.OpenListBelow | Should -BeTrue; $script:W.OpenCauses | Should -BeGreaterThan 1
    }
    It 'the cause was found: another word, and the two cards differ in shape and sign, not only in colour' {
        $script:W.FoundCard | Should -BeTrue
        $script:W.FoundWords | Should -Match 'Cause found'; $script:W.FoundWords | Should -Match 'This run found the cause'
        $script:W.FoundWords | Should -Not -Match 'quick look'
        $script:W.OpenDashed | Should -BeTrue; $script:W.OpenBar | Should -BeFalse
        $script:W.FoundDashed | Should -BeFalse; $script:W.FoundBar | Should -BeTrue
        $script:W.OpenGlyph | Should -BeGreaterThan 0; $script:W.FoundGlyph | Should -BeGreaterThan 0
        $script:W.OpenGlyph | Should -Not -Be $script:W.FoundGlyph
    }
    It 'a screen reader hears the answer as one sentence, and the look can be copied with the keyboard' {
        $script:W.OpenName | Should -Match '^Not decided yet\. Several causes fit'
        $script:W.FoundName | Should -Match '^Cause found\. This run found the cause'
        $script:W.OpenCopyButton | Should -BeTrue; $script:W.OpenCopyTab | Should -BeTrue
        $script:W.OpenCopyName | Should -Be 'Copy the quick look'
        $script:W.OpenCopied | Should -Not -BeNullOrEmpty; $script:W.OpenCopied | Should -Be $script:W.OpenLook
        $script:W.FoundCopyButton | Should -BeFalse
    }
    It 'nothing of the card is cut and it stays inside the pane: start size, smallest size, dark and contrast themes' {
        foreach ($k in 'Open', 'Found', 'MinOpen', 'DarkOpen', 'DarkFound', 'ContrastOpen', 'ContrastFound') {
            $script:W.($k + 'Card') | Should -BeTrue -Because $k
            $script:W.($k + 'Cut') | Should -BeNullOrEmpty -Because $k
            $script:W.($k + 'Fits') | Should -BeTrue -Because $k
        }
        $script:W.PSObject.Properties['DarkError'] | Should -BeNullOrEmpty; $script:W.PSObject.Properties['ContrastError'] | Should -BeNullOrEmpty
        $script:W.ContrastOpenDashed | Should -BeTrue; $script:W.ContrastFoundBar | Should -BeTrue
    }
}
