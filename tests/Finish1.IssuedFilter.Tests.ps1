# FINISH-1 B2 (AUDIT-6A A6A-35, High): the issued-certificates table must hold what its own label says. The audit, keyboard only on the
# sample: the palette entry "expire 30" marked the tile and showed the chip "Expire within 30 days of the run", while the table held
# every certificate and its footer said "Showing all 84 certificates". The quick filter (and a search or a CA) chosen before the rows
# were loaded, or while they were loading, was dropped. This test chooses a filter before the rows arrive, and during the load, and
# checks the ROWS and the "Showing" line, not only the chip. Runs are written to TestDrive only (example names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $folder = Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 400
    $script:Run = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($script:Run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))

    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($folder, $module, $outRoot, $run)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param($Text, $Title, $Icon) Write-Output ('MESSAGEBOX: ' + $Text) }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $run
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
            $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
            & $settle
            $r = [ordered]@{}
            $state = {
                # What is on show: the rows of the table, the footer, the chip, the marked tile's filter.
                [pscustomobject]@{ Rows = [int]$ui.PkiIssuedGrid.Items.Count; Showing = [string]$ui.TxtPkiIssuedShowing.Text; Chip = [string]$ui.TxtPkiQuick.Text
                    ChipOn = ([string]$ui.PkiQuickChip.Visibility -eq 'Visible'); Quick = [string]$g.PkiIssued.Quick; Total = [int]$g.PkiIssued.Rows; Loaded = [bool]$g.PkiIssued.Loaded }
            }
            # 1. The audit's route: the rows were never loaded (the Issued view was never opened); the palette entry chooses the tile.
            $r.LoadedAtStart = [bool]$g.PkiIssued.Loaded
            Invoke-MspkiGuiPaletteAction -Action 'pki:q:exp30'; & $settle
            $r.Palette = & $state
            # The reference: the same tile once the rows are loaded (the route that always worked).
            Set-MspkiGuiPkiIssuedQuick -Tag 'q:all'; & $settle
            $r.All = & $state
            Set-MspkiGuiPkiIssuedQuick -Tag 'q:exp30'; & $settle
            $r.RefExp30 = & $state
            Set-MspkiGuiPkiIssuedQuick -Tag 'q:revoked'; & $settle
            $r.RefRevoked = & $state
            Clear-MspkiGuiPkiIssuedFilter; & $settle

            # 2. A tile chosen while the rows are loading (a large CA database loads for seconds): the load is started, and before its
            #    answer is handled the tile is chosen. Nothing pumps the dispatcher between the two calls.
            $g.PkiIssued.Loaded = $false; $g.PkiIssued.Loading = $false; $g.PkiIssued.Quick = ''
            Request-MspkiGuiPkiIssuedLoad
            $r.LoadingWhenChosen = [bool]$g.PkiIssued.Loading
            Set-MspkiGuiPkiIssuedQuick -Tag 'q:revoked'
            & $settle
            $r.DuringLoad = & $state
            Clear-MspkiGuiPkiIssuedFilter; & $settle

            # 3. A search typed while the rows are loading.
            $g.PkiIssued.Loaded = $false; $g.PkiIssued.Loading = $false
            Request-MspkiGuiPkiIssuedLoad
            $ui.FltPkiIssued.Text = 'zz-no-such-certificate'
            # The search waits for a pause in typing (a timer): let it fire, then let the worker finish.
            $until = [DateTime]::UtcNow.AddSeconds(3)
            while ([DateTime]::UtcNow -lt $until) { Wait-MspkiGuiIdle -Rounds 1; Start-Sleep -Milliseconds 30 }
            & $settle
            $r.SearchDuringLoad = & $state
            $r.SearchText = [string]$ui.FltPkiIssued.Text

            $win.Close()
            [pscustomobject]$r
        }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument((Join-Path $TestDrive 'out')).AddArgument($script:Run)
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:W = @($out | Where-Object { $_ -isnot [string] })[-1]
    $script:Msg = @($out | Where-Object { $_ -is [string] })
    foreach ($k in 'Palette', 'All', 'RefExp30', 'RefRevoked', 'DuringLoad', 'SearchDuringLoad') { '{0}: {1}' -f $k, (($script:W.$k | Format-List | Out-String -Width 300).Trim() -replace '\s*\r?\n\s*', '; ') | Write-Host }
}

Describe 'A6A-35: the issued-certificates table holds what its label says' {
    It 'opened without a Windows message box, and the sample can tell a filtered table from a full one' {
        $script:Msg.Count | Should -Be 0
        $script:W.LoadedAtStart | Should -BeFalse
        $script:W.All.Rows | Should -Be 400
        $script:W.All.Showing | Should -Be 'Showing all 400 certificates'
        $script:W.RefExp30.Rows | Should -BeLessThan 400
        $script:W.RefRevoked.Rows | Should -BeLessThan 400
        $script:W.RefRevoked.Rows | Should -BeGreaterThan 0
    }
    It 'a tile chosen from the palette before the rows were ever loaded filters the rows (the audit''s route)' {
        $p = $script:W.Palette
        $p.Quick | Should -Be 'q:exp30'
        $p.ChipOn | Should -BeTrue
        $p.Chip | Should -Match '30 days'
        $p.Loaded | Should -BeTrue
        # The rows and the footer, not only the chip.
        $p.Rows | Should -Be $script:W.RefExp30.Rows
        $p.Showing | Should -Be $script:W.RefExp30.Showing
        $p.Showing | Should -Not -Match '^Showing all'
    }
    It 'a tile chosen while the rows are loading filters the rows' {
        $script:W.LoadingWhenChosen | Should -BeTrue
        $d = $script:W.DuringLoad
        $d.Quick | Should -Be 'q:revoked'
        $d.Rows | Should -Be $script:W.RefRevoked.Rows
        $d.Showing | Should -Be $script:W.RefRevoked.Showing
        $d.ChipOn | Should -BeTrue
    }
    It 'a search typed while the rows are loading filters the rows' {
        $s = $script:W.SearchDuringLoad
        $script:W.SearchText | Should -Be 'zz-no-such-certificate'
        $s.Rows | Should -Be 0
        $s.Showing | Should -Be 'Showing 0 of 400 certificates'
    }
}
