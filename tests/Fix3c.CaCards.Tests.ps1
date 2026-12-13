# FIX-3C item 2 (CHECK-3C C3C-01, rubric lines A3, A9, A10, C4): on the Overview's CA cards the name of a CA always wins over the
# rights badge. The card still used the long badge ("Healthy - 6 notes - needs local Administrators on <host>"), which left the name
# 11 px at the size the window opens at. Now, as in the Hierarchy list (Gui9.Hierarchy.Tests.ps1): the badge says the state only, the
# exact right and host stand on a line of their own that wraps, and the card's accessible name holds name, state, right and host.
# Two estates: a normal user's (every Enterprise CA healthy with notes, its settings not read) and one where the right is missing for
# one CA only (what an administrator sees for a CA of another domain). Window part: the real window, off-screen, at six sizes.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1') { . (Join-Path $script:GuiFolder $f) }
    # The administrator's estate: the same, but the right is missing for the last CA only.
    $script:OneRight = {
        param($doc)
        & $script:Gui9NeedsRights $doc
        $nr = @($doc.Findings | Where-Object { [string]$_.Id -like 'GUI9-NR-*' })
        $keep = [string]$nr[-1].Id
        $doc.Findings = @($doc.Findings | Where-Object { [string]$_.Id -notlike 'GUI9-NR-*' -or [string]$_.Id -eq $keep })
    }
    $files = [ordered]@{
        user  = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'out\user') -Change $script:Gui9NeedsRights
        admin = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'out\admin') -Change $script:OneRight
    }
    $script:Cards = @{}
    foreach ($a in $files.Keys) {
        $e = Read-MspkiGuiResults -Path $files[$a]
        $script:Cards[$a] = @(foreach ($ca in @($e.Inventory.EnterpriseCAs)) { Get-MspkiGuiCaCard -CA $ca -Findings @($e.Findings) -Inventory $e.Inventory -RunInfo $e.RunInfo })
    }

    $body = {
        $inf = [System.Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity)
        $isCut = { param($tb) $tb.Measure($inf); $c = (($tb.DesiredSize.Width - $tb.Margin.Left - $tb.Margin.Right) -gt $tb.ActualWidth + 0.6); $tb.InvalidateMeasure(); $c }
        $texts = {
            param($root)
            $found = New-Object System.Collections.ArrayList
            $walk = New-Object System.Collections.Stack; $walk.Push($root)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                if ($el -is [System.Windows.Controls.TextBlock] -and [string]$el.Text) { [void]$found.Add($el) }
                if ($el -is [System.Windows.Media.Visual]) { $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el); for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) } }
            }
            return $found.ToArray()
        }
        $buttonOf = {
            param($root)
            $walk = New-Object System.Collections.Stack; $walk.Push($root)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.Controls.Button]) { return $el }
                if ($el -is [System.Windows.Media.Visual]) { $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el); for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) } }
            }
        }
        $bad = New-Object System.Collections.ArrayList; $facts = New-Object System.Collections.ArrayList
        $minSize = Get-MspkiGuiSnapshotMinimumSize -Window $win
        $sizes = [ordered]@{ open = @(1360, 860); min = @($minSize.Width, $minSize.Height); w150 = @(1280, 672); s150 = @(1280, 720); s125 = @(1536, 864); fhd = @(1920, 1080); again = @($minSize.Width, $minSize.Height) }
        Select-MspkiGuiTab -Index 0; & $settle
        foreach ($sz in $sizes.Keys) {
            Set-MspkiGuiSnapshotLayout -Window $win -Width $sizes[$sz][0] -Height $sizes[$sz][1]; & $settle
            $n = 0; $rights = 0; $narrow = 1e9; $hostNarrow = 1e9
            foreach ($card in @($ui.CaList.Items)) {
                $c = $ui.CaList.ItemContainerGenerator.ContainerFromItem($card)
                if ($null -eq $c) { [void]$bad.Add(('{0}: no card for {1}' -f $sz, $card.Name)); continue }
                $n++
                $btn = & $buttonOf $c
                $all = @(& $texts $c)
                $name = @($all | Where-Object { [string]$_.Text -eq [string]$card.Name })[0]
                if ($null -eq $name) { [void]$bad.Add(('{0}: the name of {1} is not on show' -f $sz, $card.Name)); continue }
                $narrow = [math]::Min($narrow, [double]$name.ActualWidth)
                if (& $isCut $name) { [void]$bad.Add(('{0}: the name "{1}" is cut ({2:N0} px)' -f $sz, $card.Name, $name.ActualWidth)) }
                $hostText = @($all | Where-Object { [string]$_.Text -eq [string]$card.Host })[0]
                if ($null -eq $hostText) { [void]$bad.Add(('{0}: the host of {1} is not on show' -f $sz, $card.Name)) } else { $hostNarrow = [math]::Min($hostNarrow, [double]$hostText.ActualWidth) }
                # The badge: the state only, whole, inside the card.
                $state = [string]$card.StatePill.Text
                foreach ($t in @($all | Where-Object { [string]$_.Text -match '^(Healthy|No findings).*needs ' })) { [void]$bad.Add(('{0}: the badge of {1} still holds the right' -f $sz, $card.Name)) }
                $pill = @($all | Where-Object { [string]$_.Text -eq $state })[0]
                if ($null -eq $pill) { [void]$bad.Add(('{0}: the badge "{1}" of {2} is not on show' -f $sz, $state, $card.Name)) }
                elseif (& $isCut $pill) { [void]$bad.Add(('{0}: the badge "{1}" of {2} is cut' -f $sz, $state, $card.Name)) }
                foreach ($t in $all) {
                    $x = $t.TransformToAncestor($btn).Transform([System.Windows.Point]::new($t.ActualWidth, 0)).X
                    if ($x -gt $btn.ActualWidth + 0.5) { [void]$bad.Add(('{0}: "{1}" ends at {2:N0}, outside the card of {3} ({4:N0})' -f $sz, $t.Text, $x, $card.Name, $btn.ActualWidth)) }
                }
                # The right: on its own line, in full, in text that wraps, under the name.
                $need = [string]$card.RightsText
                $say = [string][System.Windows.Automation.AutomationProperties]::GetName($btn)
                foreach ($part in @([string]$card.Name, $state, $need)) { if ($part -and -not $say.Contains($part)) { [void]$bad.Add(('{0}: the accessible name of {1} does not hold "{2}": {3}' -f $sz, $card.Name, $part, $say)) } }
                if (-not $need) { continue }
                $rights++
                $line = @($all | Where-Object { ([string]$_.Text).EndsWith($need) -and [string]$_.Text -ne [string]$card.StatusPill.Text })[0]
                if ($null -eq $line) { [void]$bad.Add(('{0}: the right of {1} has no line of its own' -f $sz, $card.Name)); continue }
                if ($line.TextWrapping -eq [System.Windows.TextWrapping]::NoWrap -or $line.TextTrimming -ne [System.Windows.TextTrimming]::None) { [void]$bad.Add(('{0}: the right of {1} does not wrap' -f $sz, $card.Name)) }
                $y = $line.TransformToAncestor($btn).Transform([System.Windows.Point]::new(0, 0)).Y; $ny = $name.TransformToAncestor($btn).Transform([System.Windows.Point]::new(0, 0)).Y
                if ($y -lt $ny + $name.ActualHeight) { [void]$bad.Add(('{0}: the right of {1} is not under its name' -f $sz, $card.Name)) }
            }
            [void]$facts.Add(('{0}: cards {1}, with a right {2}, narrowest name {3:N0} px, narrowest host {4:N0} px' -f $sz, $n, $rights, $narrow, $hostNarrow))
        }
        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]@{ Bad = $bad.ToArray(); Facts = $facts.ToArray() }
    }.ToString()
    $script:W = @{}
    foreach ($a in $files.Keys) {
        $script:W[$a] = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $files[$a], (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $body) | Select-Object -Last 1
        Save-Gui9Dump -Name ('Fix3c.CaCards-' + $a) -Value $script:W[$a]
    }
}

Describe 'C3C-01: the data of a CA card' {
    It '<_>: the state, the line with the right and the accessible name of every card' -ForEach 'user', 'admin' {
        $with = @($script:Cards[$_] | Where-Object { [string]$_.RightsText })
        if ($_ -eq 'user') { $with.Count | Should -BeGreaterThan 2 } else { $with.Count | Should -Be 1 }
        foreach ($c in $script:Cards[$_]) {
            $c.StatePill.Text | Should -Not -Match 'needs '
            $c.Say | Should -Match ('^' + [regex]::Escape($c.Name))
            $c.Say.Contains([string]$c.StatePill.Text) | Should -BeTrue -Because $c.Say
            $c.HasRights | Should -Be ([bool][string]$c.RightsText)
            if ($c.HasRights) {
                $c.RightsText | Should -Match '^needs local Administrators on \S+$'
                $c.RightsLine | Should -Be ('CA-side settings not read: ' + $c.RightsText)
                $c.Say.Contains([string]$c.RightsLine) | Should -BeTrue -Because $c.Say
            }
            else { $c.RightsLine | Should -Be '' }
        }
    }
}

Describe 'C3C-01: the CA cards in the window, at the size it opens at, the minimum size, 150 %, 125 % and 1920 x 1080' {
    It '<_>: every card was measured at every size' -ForEach 'user', 'admin' {
        @($script:W[$_].Facts).Count | Should -Be 7 -Because (@($script:W[$_].Facts) -join '; ')
        foreach ($f in @($script:W[$_].Facts)) { $f | Should -Match $(if ($_ -eq 'user') { 'with a right [3-9]' } else { 'with a right 1' }) }
    }
    It '<_>: the name, the host and the badge are on show, the name and the badge are whole, and the right has its own line' -ForEach 'user', 'admin' {
        (@($script:W[$_].Bad) -join "`n") | Should -Be '' -Because (@($script:W[$_].Facts) -join '; ')
    }
}
