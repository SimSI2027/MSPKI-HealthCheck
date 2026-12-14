# GUI-9 item 7: the texts that FIX-3B made longer still fit. docs\FIX-3B.md ("Text that grew in this session") lists five, and the
# key of the Quantum Readiness page (C3B-07) wraps since then:
#   1. the conditions of a stage, whose evidence can name several hosts and the right, and the "partial" reasons under them;
#   2. the key's "Weak today" line, and the title and reason of the plan card PQ-03;
#   3. "Where to run it" of the fix script RP-16;
#   4. the line of a PKI services card that stands for several CAs (three lines at most, then an ellipsis, all of it in the tooltip);
#   5. the footer of the Timeline with a lookalike.
# Each is put on show in the real window, off-screen, with long example values, at the minimum size, 125 % (1536 x 864) and both
# 150 % sizes (1280 x 720, 1280 x 672), in the light, dark and high-contrast palettes: it is there, it is whole (it wraps, or it
# ends in an ellipsis and its tooltip holds all of it), and the cut-text audit of GUI-9 finds nothing in its card.
# Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    $script:Hosts = 'local Administrators on ca01.emea.corp.example.test; local Administrators on ca02.emea.corp.example.test; local Administrators on pqc-sub01.emea.corp.example.test; local Administrators on pqc-root01.emea.corp.example.test'
    $script:Know = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\QuantumReadiness.psd1')
    $script:WeakToday = [string](@($script:Know.Classes | Where-Object { $_.Id -eq 'WeakToday' })[0].Meaning)
    $script:Pq03 = $script:Know.Findings['PQ-03']

    $long = {
        param($doc)
        # 1. Stage conditions and partial reasons that name four hosts and the right.
        $q = $doc.Inventory.QuantumReadiness
        # (The page lists the conditions of the stage reached and of the next one; every stage gets the long evidence.)
        foreach ($s in @($q.Stages)) {
            foreach ($c in @($s.Criteria)) { $c.Evidence = ('could not check: the build and key provider of 4 of 4 CA hosts were not read (it needs {0})' -f $script:Hosts) }
        }
        $q.Stage.Partial = $true
        $q.Stage.PartialReasons = @(('the build and key provider of 4 of 4 CA host(s) were not read (it needs {0})' -f $script:Hosts), 'this Windows can''t verify ML-DSA-87 in the chain of Example-PQC-Sub-CA')
        # 2. The plan card PQ-03 with the words of the knowledge file.
        $card = @($q.Cards)[0] | Select-Object -Property *
        $card.Id = 'PQ-03'; $card.FindingId = ''; $card.Title = [string]$script:Pq03.Title; $card.WhyItMatters = [string]$script:Pq03.Why; $card.WhatToPlan = [string]$script:Pq03.Plan
        $card.Target = 'Example-Legacy-Root-CA'; $card.WhatWasFound = 'Example-Legacy-Root-CA: a DSA key of 1024 bits and a SHA-1 signature in its CA certificate.'; $card.Items = @('Example-Legacy-Root-CA: DSA 1024, sha1DSA')
        $q.Cards = @($card) + @($q.Cards)
        # 3 and 4: a finding that RP-16 repairs (a confirmed cause), and the same "could not check" for five CAs on the NDES card.
        $extra = & (Get-Module MspkiHealthCheck) {
            $common = @{ Sources = @('Test'); Confidence = 'Confirmed'; Stage = 'Analysis'; Evidence = @('Test data (example names).') }
            $web = New-MspkiFinding @common -Category 'WebEnrollment' -Target 'http://ca01.emea.corp.example.test/certsrv/' -RelatedCA 'Example-Sub-CA2' -Status 'Warning' -StatusCode 'CONFIG_RISK' -Message 'Web Enrollment on ca01.emea.corp.example.test asks for a Windows sign-in over plain HTTP.'
            Add-MspkiConfirmedCause -Finding $web -Cause 'web-enrollment-windows-signin-http' -Evidence 'This run asked http://ca01.emea.corp.example.test/certsrv/ without credentials and got a Windows sign-in challenge over HTTP.'
            $web.Id = 'F9601'; $web | Add-Member -NotePropertyName EntityIds -NotePropertyValue @() -Force
            $ndes = @(foreach ($i in 1..5) {
                    $ca = 'Example Issuing CA 0{0} for Devices and Network Equipment EMEA' -f $i
                    $f = New-MspkiFinding @common -Category 'NDES' -Target $ca -RelatedCA $ca -Status 'Skipped' -StatusCode 'UNSUPPORTED' -Message ('The CA database of {0} was not read for NDES evidence: the CA database reader (part of the AD CS management tools) is not installed on this computer.' -f $ca)
                    $f.Id = 'F961{0}' -f $i; $f | Add-Member -NotePropertyName EntityIds -NotePropertyValue @() -Force
                    $f
                })
            [void](Set-MspkiFindingKey -Findings (@($web) + $ndes))
            @($web) + $ndes
        }
        $doc.Findings = @($doc.Findings) + @($extra)
        # 5. A lookalike of an issuing CA (the same subject, none of the CA's keys): its own group on the Timeline, counted apart.
        $src = @($doc.Graph.Entities | Where-Object { [string]$_.Type -eq 'CACertificate' -and [string]$_.Properties.Subject -ne [string]$_.Properties.Issuer -and [string]$_.Properties.CAName })[0]
        if ($null -ne $src) {
            $props = [ordered]@{}; foreach ($p in $src.Properties.PSObject.Properties) { $props[$p.Name] = $p.Value }
            $props['Lookalike'] = $true; $props['LookalikeOf'] = [string]$src.Properties.CAName; $props['CAName'] = ''; $props['Lifecycle'] = 'Historical'; $props['Generation'] = '1'
            $look = [ordered]@{}; foreach ($p in $src.PSObject.Properties) { $look[$p.Name] = $p.Value }
            $look['Id'] = 'cacert:LOOKALIKE0000000000000000000000000000000'; $look['Properties'] = [pscustomobject]$props
            $doc.Graph.Entities = @($doc.Graph.Entities) + @([pscustomobject]$look)
        }
    }
    $runFile = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'out\estate') -Change $long

    $body = {
        $r = [ordered]@{}
        $min = Get-MspkiGuiSnapshotMinimumSize -Window $win
        $inf = [System.Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity)
        $textOf = { param($tb) if ($tb.Inlines.Count -gt 0 -and -not [string]$tb.Text) { (New-Object System.Windows.Documents.TextRange($tb.ContentStart, $tb.ContentEnd)).Text } else { [string]$tb.Text } }
        # Every text block on show under a root whose words hold a marker.
        $find = {
            param($rootEl, [string]$marker)
            $hit = New-Object System.Collections.ArrayList
            $walk = New-Object System.Collections.Stack; $walk.Push($rootEl)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                if ($el -is [System.Windows.Controls.TextBlock] -and (& $textOf $el).Contains($marker)) { [void]$hit.Add($el) }
                if ($el -is [System.Windows.Media.Visual]) { $n = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el); for ($i = 0; $i -lt $n; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) } }
            }
            $hit.ToArray()
        }
        # '' when a text block shows all of its words in the room it got; 'trimmed' when it ends in an ellipsis and a tooltip above it
        # holds all of them; otherwise what is wrong.
        $fitOf = {
            param($tb)
            if ($null -eq $tb) { return 'missing' }
            $w = [double]$tb.ActualWidth; $h = [double]$tb.ActualHeight
            $mw = [double]$tb.Margin.Left + [double]$tb.Margin.Right; $mh = [double]$tb.Margin.Top + [double]$tb.Margin.Bottom
            $wraps = ($tb.TextWrapping -ne [System.Windows.TextWrapping]::NoWrap)
            $maxH = $tb.MaxHeight; $tb.MaxHeight = [double]::PositiveInfinity
            # (One pixel more than it has: a width is rounded to whole pixels when it is laid out.)
            if ($wraps) { $tb.Measure([System.Windows.Size]::new(($w + $mw + 1.0), [double]::PositiveInfinity)) } else { $tb.Measure($inf) }
            $needW = $tb.DesiredSize.Width - $mw; $needH = $tb.DesiredSize.Height - $mh
            $tb.MaxHeight = $maxH; $tb.InvalidateMeasure()
            $cut = ($needH -gt $h + 0.6) -or (-not $wraps -and $needW -gt $w + 0.6)
            if (-not $cut) { return '' }
            if ($tb.TextTrimming -eq [System.Windows.TextTrimming]::None) { return ('cut without an ellipsis: needs {0:N0} x {1:N0}, has {2:N0} x {3:N0}' -f $needW, $needH, $w, $h) }
            $full = (Remove-MspkiGuiBreakHint -Text (& $textOf $tb)).Trim()
            $tip = & $cutTipOf $tb
            if ($null -eq $tip -or -not (Remove-MspkiGuiBreakHint -Text ([string]$tip)).Contains($full)) { return 'ends in an ellipsis, but no tooltip holds all of it' }
            'trimmed'
        }
        # Brings an element on show (its page may scroll) and lays the window out.
        $show = { param($el) if ($null -ne $el) { $el.BringIntoView(); & $settle; $win.UpdateLayout() } }
        $tabOf = { param($tab) Select-MspkiGuiTab -Index ([int]$ui.Tabs.Items.IndexOf($tab)); & $settle }

        # A live run (fix scripts are offered only for a check run in this window).
        $d = Read-MspkiGuiResults -Path $results
        Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $results); ResultsPath = $results; ReportPath = '' })
        & $settle
        $webId = ''
        foreach ($n in 1..100) {
            $webId = [string](@($g.Data.Findings | Where-Object { [string]$_.Category -eq 'WebEnrollment' -and [string]$_.Target -like '*emea*' } | ForEach-Object { [string]$_.Id } | Where-Object { $null -ne $g.FixMap -and $g.FixMap.ContainsKey($_) -and [int]$g.FixMap[$_] -ge 1 }) | Select-Object -First 1)
            if ($webId) { break }; & $settle; Start-Sleep -Milliseconds 50
        }
        $r.WebFindingOffered = [bool]$webId
        & $mark ('live run shown; web finding offered: ' + [bool]$webId)

        $r.At = New-Object System.Collections.ArrayList
        $sizes = @(@('min', $min.Width, $min.Height), @('s125', 1536, 864), @('s150', 1280, 720), @('w150', 1280, 672))
        foreach ($mode in 'Light', 'Dark', 'HighContrast') {
            if ($mode -eq 'HighContrast') {
                # The high-contrast palette, put in the way the window does when Windows turns a contrast theme on. Outside a contrast
                # theme the desktop's system colours are none, so the colours of one Windows ships are used (as tests\Gui8.Rubric does).
                if ([System.Windows.SystemParameters]::HighContrast) { Set-MspkiGuiPalette -Window $win -Theme HighContrast }
                else { Set-MspkiGuiPalette -Window $win -Theme HighContrast -Colors $script:MspkiGuiContrastThemes[@($script:MspkiGuiContrastThemes.Keys)[0]] }
                $g.ThemeEffective = 'HighContrast'
                if ($null -ne $g.Score) { Update-MspkiGuiScoreView -Score $g.Score; Update-MspkiGuiActionView -Actions $g.Actions; Invoke-MspkiGuiMapDraw -Force }
                if ($null -ne $g.MapPageDrawn) { Update-MspkiGuiMapPage }
                & $settle
            }
            else { Set-MspkiGuiTheme -Mode $mode -Force; & $settle }
            foreach ($sz in $sizes) {
                Set-MspkiGuiSnapshotLayout -Window $win -Width $sz[1] -Height $sz[2]; & $settle
                $tag = '{0} {1}' -f $sz[0], $mode
                $o = [ordered]@{ Where = $tag }
                $hardBefore = $cutHard.Count; $softBefore = $cutSoft.Count

                & $mark ($tag + ': start')
                # ---- Quantum Readiness: the conditions, the partial reasons, the plan card PQ-03, the key ----
                & $tabOf $ui.TabQuantum
                foreach ($n in 1..40) { if ($ui.QrBody.IsVisible -and $null -ne $ui.QrBody.DataContext) { break }; & $settle; Start-Sleep -Milliseconds 50 }
                $ev = @(& $find $ui.QrCriteria 'pqc-root01.emea.corp.example.test')
                & $show ($ev | Select-Object -First 1)
                $o.Conditions = $ev.Count; $o.ConditionsFit = (@($ev | ForEach-Object { & $fitOf $_ } | Where-Object { $_ }) -join '; ')
                & $cutAudit ($tag + ' quantum-conditions') $ui.QrStageCard
                $pr = @(& $find $ui.QrPartial 'pqc-root01.emea.corp.example.test')
                & $show ($pr | Select-Object -First 1)
                $o.Reasons = $pr.Count; $o.ReasonsFit = (@($pr | ForEach-Object { & $fitOf $_ } | Where-Object { $_ }) -join '; ')
                & $cutAudit ($tag + ' quantum-partial') $ui.QrPartial
                $title = @(& $find $ui.QrPlan 'Weak today: SHA-1 or MD5')
                & $show ($title | Select-Object -First 1)
                $why = @(& $find $ui.QrPlan 'FIPS 186-5')
                $o.CardTitle = $title.Count; $o.CardWhy = $why.Count
                $o.CardFit = (@(@($title) + @($why) | ForEach-Object { & $fitOf $_ } | Where-Object { $_ }) -join '; ')
                & $show ($why | Select-Object -First 1)
                & $cutAudit ($tag + ' quantum-plan') $ui.QrPlan
                $key = @(& $find $ui.QrClasses 'or DSA at any size')
                & $show ($key | Select-Object -First 1)
                $o.Key = $key.Count; $o.KeyFit = (@($key | ForEach-Object { & $fitOf $_ } | Where-Object { $_ }) -join '; ')
                $o.KeyLines = $(if ($key.Count) { [int][math]::Round($key[0].ActualHeight / [math]::Max(1.0, $key[0].FontSize * 1.33)) } else { 0 })
                $o.KeyWraps = $(if ($key.Count) { [string]$key[0].TextWrapping } else { '' })
                & $cutAudit ($tag + ' quantum-key') $ui.QrCoverageCard

                & $mark ($tag + ': quantum done')
                # ---- Timeline: the footer with a lookalike ----
                & $tabOf $ui.TabTimeline
                $ui.RbTlCerts.IsChecked = $true; & $settle
                $o.Footer = [string]$ui.TxtTlStats.Text
                $o.FooterOnShow = [bool]$ui.TxtTlStats.IsVisible
                $o.FooterFit = [string](& $fitOf $ui.TxtTlStats)
                & $cutAudit ($tag + ' timeline-footer') $ui.TxtTlStats.Parent

                & $mark ($tag + ': timeline done')
                # ---- PKI services: one line for five CAs ----
                & $tabOf $ui.TabServices
                $line = @(& $find $ui.SvcList 'and 4 other CAs')
                & $show ($line | Select-Object -First 1)
                $o.ServiceLine = $line.Count
                $o.ServiceLineFit = (@($line | ForEach-Object { & $fitOf $_ } | Where-Object { $_ }) -join '; ')
                $o.ServiceLineHigh = $(if ($line.Count) { [double]$line[0].ActualHeight } else { 0 })
                if ($line.Count) {
                    $btn = $line[0]; while ($null -ne $btn -and $btn -isnot [System.Windows.Controls.Button]) { $btn = [System.Windows.Media.VisualTreeHelper]::GetParent($btn) }
                    $o.ServiceLineName = $(if ($null -ne $btn) { [string][System.Windows.Automation.AutomationProperties]::GetName($btn) } else { '' })
                }
                & $cutAudit ($tag + ' services') $ui.SvcList

                & $mark ($tag + ': services done')
                # ---- the fix-script screen of RP-16: "Where to run it" ----
                $o.Where16 = ''; $o.Where16Fit = 'not opened'
                $finding = @($g.Data.Findings | Where-Object { [string]$_.Id -eq $webId })[0]
                if ($null -ne $finding -and (Open-MspkiGuiFixSheet -Finding $finding)) {
                    & $settle
                    $box = Find-MspkiGuiSnapshotVisual -Root $ui.FixCard -Test { param($v) $v -is [System.Windows.Controls.TextBox] -and $v.IsVisible -and [string][System.Windows.Automation.AutomationProperties]::GetName($v) -eq 'Where to run it' }
                    if ($null -ne $box) {
                        & $show $box
                        $o.Where16 = [string]$box.Text
                        $why16 = ''
                        if ([string]$box.TextWrapping -eq 'NoWrap') { $why16 = 'does not wrap' }
                        elseif ($box.ExtentHeight -gt ($box.ViewportHeight + 1.0)) { $why16 = ('{0:N0} px of its lines are not on show' -f ($box.ExtentHeight - $box.ViewportHeight)) }
                        elseif ($box.ExtentWidth -gt ($box.ViewportWidth + 1.0)) { $why16 = ('{0:N0} px of its width are not on show' -f ($box.ExtentWidth - $box.ViewportWidth)) }
                        else {
                            # Whole inside the sheet's scroll area after it was brought on show.
                            $bb = $box.TransformToAncestor($ui.FixScroll).TransformBounds([System.Windows.Rect]::new(0, 0, $box.ActualWidth, $box.ActualHeight))
                            if ($bb.Left -lt -0.6 -or $bb.Right -gt ($ui.FixScroll.ActualWidth + 0.6)) { $why16 = 'wider than the sheet' }
                            elseif ($box.ActualHeight -le $ui.FixScroll.ViewportHeight -and ($bb.Top -lt -0.6 -or $bb.Bottom -gt ($ui.FixScroll.ActualHeight + 0.6))) { $why16 = 'not brought on show by the scroll bar' }
                        }
                        $o.Where16Fit = $why16
                        $o.Where16Name = [string]$ui.TxtFixTitle.Text
                    }
                    else { $o.Where16Fit = 'no "Where to run it" on the sheet' }
                    & $cutAudit ($tag + ' fix-sheet') $ui.FixCard
                    [void](Close-MspkiGuiFixSheet); & $settle
                }
                $o.Hard = @($cutHard | Select-Object -Skip $hardBefore)
                $o.Soft = @($cutSoft | Select-Object -Skip $softBefore)
                [void]$r.At.Add([pscustomobject]$o)
            }
        }
        Set-MspkiGuiTheme -Mode Light -Force
        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]$r
    }.ToString()
    $script:R = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $script:Gui9Measure + "`n" + $script:Gui9CutAudit + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Gui9.Fit' -Value $script:R
    $script:Cases = @(foreach ($m in 'Light', 'Dark', 'HighContrast') { foreach ($s in 'min', 's125', 's150', 'w150') { '{0} {1}' -f $s, $m } })
    $script:AtOf = { param([string]$where) @($script:R.At | Where-Object { $_.Where -eq $where })[0] }
}

Describe 'GUI-9 item 7: the texts FIX-3B lengthened fit at the minimum size, 125 %, 150 % and in three palettes' {
    It 'looked at twelve combinations of size and palette, in a live run that offers the script of RP-16' {
        @($script:R.At).Count | Should -Be 12
        $script:R.WebFindingOffered | Should -BeTrue
    }
    It 'the conditions of a stage with four hosts and the right wrap and are whole (<_>)' -ForEach @('min Light', 's125 Light', 's150 Light', 'w150 Light', 'min Dark', 's125 Dark', 's150 Dark', 'w150 Dark', 'min HighContrast', 's125 HighContrast', 's150 HighContrast', 'w150 HighContrast') {
        $at = & $script:AtOf $_
        $at.Conditions | Should -BeGreaterOrEqual 1
        $at.ConditionsFit | Should -Be ''
        $at.Reasons | Should -BeGreaterOrEqual 1
        $at.ReasonsFit | Should -Be ''
    }
    It 'the key''s "Weak today" line and the title and reason of PQ-03 wrap and are whole (<_>)' -ForEach @('min Light', 's125 Light', 's150 Light', 'w150 Light', 'min Dark', 's125 Dark', 's150 Dark', 'w150 Dark', 'min HighContrast', 's125 HighContrast', 's150 HighContrast', 'w150 HighContrast') {
        $at = & $script:AtOf $_
        $at.Key | Should -Be 1
        $at.KeyFit | Should -Be ''
        $at.KeyWraps | Should -Be 'Wrap'
        $at.CardTitle | Should -BeGreaterOrEqual 1
        $at.CardWhy | Should -BeGreaterOrEqual 1
        $at.CardFit | Should -Be ''
    }
    It 'the key text is the knowledge file''s (it names DSA), and its line may wrap: at these sizes it has the room for one line' {
        $script:WeakToday | Should -Match 'or DSA at any size'
        foreach ($at in $script:R.At) { $at.KeyLines | Should -BeGreaterOrEqual 1 -Because $at.Where }
    }
    It 'RP-16''s "Where to run it" is on its sheet, wraps and is whole (<_>)' -ForEach @('min Light', 's125 Light', 's150 Light', 'w150 Light', 'min Dark', 's125 Dark', 's150 Dark', 'w150 Dark', 'min HighContrast', 's125 HighContrast', 's150 HighContrast', 'w150 HighContrast') {
        $at = & $script:AtOf $_
        $at.Where16 | Should -Match 'Run it on the server that the health check named\.$'
        $at.Where16Fit | Should -Be ''
    }
    It 'the line of a services card for five CAs is whole, or ends in an ellipsis after three lines with all of it in the tooltip and the accessible name (<_>)' -ForEach @('min Light', 's125 Light', 's150 Light', 'w150 Light', 'min Dark', 's125 Dark', 's150 Dark', 'w150 Dark', 'min HighContrast', 's125 HighContrast', 's150 HighContrast', 'w150 HighContrast') {
        $at = & $script:AtOf $_
        $at.ServiceLine | Should -Be 1
        $at.ServiceLineFit | Should -BeIn @('', 'trimmed')
        $at.ServiceLineHigh | Should -BeLessOrEqual 54.5
        $at.ServiceLineName | Should -Match 'and 4 other CAs\) was not read for NDES evidence: the CA database reader \(part of the AD CS management tools\) is not installed on this computer\.$'
    }
    It 'the footer of the Timeline with a lookalike is on show and whole (<_>)' -ForEach @('min Light', 's125 Light', 's150 Light', 'w150 Light', 'min Dark', 's125 Dark', 's150 Dark', 'w150 Dark', 'min HighContrast', 's125 HighContrast', 's150 HighContrast', 'w150 HighContrast') {
        $at = & $script:AtOf $_
        $at.Footer | Should -Match '1 lookalike$'
        $at.FooterOnShow | Should -BeTrue
        $at.FooterFit | Should -Be ''
    }
    It 'the cut-text audit finds nothing in those cards and sheets, at any size or palette' {
        (@($script:R.At | ForEach-Object { $_.Hard }) -join "`n") | Should -Be ''
        (@($script:R.At | ForEach-Object { $_.Soft }) -join "`n") | Should -Be ''
    }
}
