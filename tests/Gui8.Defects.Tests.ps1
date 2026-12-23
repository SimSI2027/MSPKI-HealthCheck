# GUI-8 Priority 1, the pure side (no window): V2-03 (the Administrator badge in high contrast), G7-6 (the minimum height and the
# short-window rule), V2-09 (the map's opening view and the minimap's corner), F15-1 (a lookalike certificate is labelled as a
# lookalike leftover) and D69 in the window (a line that says an account needs rights names the exact right and the host or CA).
# The window side is tests\Gui8.DefectsWindow.Tests.ps1. Example names only (example.test and the fictional demo world).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1', 'GuiCerts.ps1', 'GuiTheme.ps1') { . (Join-Path $script:GuiFolder $f) }
    $script:Light = Read-MspkiGuiPaletteColor -Path (Join-Path $script:GuiFolder 'Palette.Light.xaml')
    $script:Dark = Read-MspkiGuiPaletteColor -Path (Join-Path $script:GuiFolder 'Palette.Dark.xaml')
    $script:Xaml = [System.IO.File]::ReadAllText((Join-Path $script:GuiFolder 'MainWindow.xaml'), [System.Text.Encoding]::UTF8)
    $script:Hex = { param($c) '#{0:X2}{1:X2}{2:X2}' -f $c.R, $c.G, $c.B }
}

Describe 'V2-03: the Administrator badge is readable in high contrast' {
    It 'takes its three colours from the palettes, the same in light and dark (the header is dark in both)' {
        foreach ($k in 'B.HeaderAdminBack', 'B.HeaderAdminLine', 'B.HeaderAdminFore') {
            $script:Light.ContainsKey($k) | Should -BeTrue -Because $k
            $script:Dark[$k] | Should -Be $script:Light[$k] -Because $k
        }
        $badge = [regex]::Match($script:Xaml, '(?s)<DataTemplate x:Key="HeaderBadge">.*?</DataTemplate>').Value
        $badge | Should -Not -BeNullOrEmpty
        $badge | Should -Not -Match '"#[0-9A-Fa-f]{6,8}"'
        $badge | Should -Match 'DynamicResource B\.HeaderAdminBack'
    }
    It 'keeps the word and the glyph at 4.5:1 on the badge in the <Name> palette' -ForEach @(@{ Name = 'light' }, @{ Name = 'dark' }) {
        $p = $(if ($Name -eq 'light') { $script:Light } else { $script:Dark })
        Get-MspkiGuiContrastRatio -Foreground $p['B.OnHeader'] -Background $p['B.HeaderAdminBack'] | Should -BeGreaterOrEqual 4.5
        Get-MspkiGuiContrastRatio -Foreground $p['B.HeaderAdminFore'] -Background $p['B.HeaderAdminBack'] | Should -BeGreaterOrEqual 4.5
        Get-MspkiGuiContrastRatio -Foreground $p['B.HeaderAdminLine'] -Background $p['B.Header'] | Should -BeGreaterOrEqual 3
    }
    It 'draws the badge in high contrast with the caption''s own system colours: the word on the badge reads as the title does' {
        $hc = New-MspkiGuiHighContrastPalette -Keys @($script:Light.Keys)
        $hc['B.HeaderAdminBack'] | Should -Be ([System.Windows.SystemColors]::ActiveCaptionBrush)
        $hc['B.HeaderAdminLine'] | Should -Be ([System.Windows.SystemColors]::ActiveCaptionTextBrush)
        $hc['B.HeaderAdminFore'] | Should -Be ([System.Windows.SystemColors]::ActiveCaptionTextBrush)
        # The word (B.OnHeader) on the badge has exactly the contrast the window title has on the caption: never less.
        $word = & $script:Hex $hc['B.OnHeader'].Color; $back = & $script:Hex $hc['B.HeaderAdminBack'].Color; $caption = & $script:Hex $hc['B.Header'].Color
        (Get-MspkiGuiContrastRatio -Foreground $word -Background $back) | Should -Be (Get-MspkiGuiContrastRatio -Foreground $word -Background $caption)
    }
}

Describe 'G7-6: the minimum height fits a 1920 x 1080 screen at 150 % with the taskbar' {
    It 'allows a window of 600 px or less in height (the work area there is 1280 x 672)' {
        $m = [regex]::Match($script:Xaml, '<Window[^>]*?MinWidth="(?<w>\d+)"[^>]*?MinHeight="(?<h>\d+)"')
        $m.Success | Should -BeTrue
        [int]$m.Groups['h'].Value | Should -BeLessOrEqual 600
        [int]$m.Groups['w'].Value | Should -BeLessOrEqual 1280
    }
    It 'calls a window short below 740 px (a 1920 x 1080 screen at 150 %, a 1366 x 768 screen), and never one that is not laid out yet' {
        Test-MspkiGuiShortWindow -ViewHeight 600 | Should -BeTrue
        Test-MspkiGuiShortWindow -ViewHeight 672 | Should -BeTrue
        Test-MspkiGuiShortWindow -ViewHeight 720 | Should -BeTrue
        Test-MspkiGuiShortWindow -ViewHeight 739.5 | Should -BeTrue
        Test-MspkiGuiShortWindow -ViewHeight 740 | Should -BeFalse
        Test-MspkiGuiShortWindow -ViewHeight 821 | Should -BeFalse
        Test-MspkiGuiShortWindow -ViewHeight 1080 | Should -BeFalse
        Test-MspkiGuiShortWindow -ViewHeight 0 | Should -BeFalse
    }
    It 'gives a short window''s page margins to its content, and leaves a small-margin page alone' {
        $std = Get-MspkiGuiPageMargin -Top 20 -Bottom 24
        $std.Top | Should -Be 20; $std.Bottom | Should -Be 24
        $bar = Get-MspkiGuiPageMargin -Top 20 -Bottom 24 -Tight $true
        $bar.Top | Should -Be 10; $bar.Bottom | Should -Be 14
        $short = Get-MspkiGuiPageMargin -Top 20 -Bottom 24 -Short $true
        $short.Top | Should -Be 12; $short.Bottom | Should -Be 12
        $both = Get-MspkiGuiPageMargin -Top 20 -Bottom 24 -Tight $true -Short $true
        $both.Top | Should -Be 8; $both.Bottom | Should -Be 8
        $small = Get-MspkiGuiPageMargin -Top 0 -Bottom 0 -Tight $true -Short $true
        $small.Top | Should -Be 0; $small.Bottom | Should -Be 0
    }
    It 'hides the line under a page title in a short window (the style follows the root''s tag)' {
        $style = [regex]::Match($script:Xaml, '(?s)<Style x:Key="PageSub".*?</Style>').Value
        $style | Should -Match 'ElementName=RootBorder\}" Value="Short"'
    }
}

Describe 'V2-09: the map opens without a node cut by the top edge' {
    BeforeAll {
        # Nodes cut by the top edge of the view at an offset: top above the edge, bottom below it.
        $script:CutAt = { param([double]$y, [double]$s, [double[]]$c, [double]$half = 26) @($c | Where-Object { ($y + ($_ - $half) * $s) -lt 0 -and ($y + ($_ + $half) * $s) -gt 0 }).Count }
    }
    It 'leaves an offset alone when nothing is cut' {
        Get-MspkiGuiMapSnapY -Y 8 -Scale 0.84 -Centers @(66.0, 124.0, 182.0) | Should -Be 8
        Get-MspkiGuiMapSnapY -Y -500 -Scale 1 -Centers @() | Should -Be -500
    }
    It 'moves the map so that a node half under the top edge is whole or out of view, whichever is nearer' {
        # One column, rows every 58 px; at -100 the node at 124 is cut (its box is 98..150).
        $c = [double[]]@(66, 124, 182, 240, 298)
        (& $script:CutAt -100 1 $c) | Should -Be 1
        $y = Get-MspkiGuiMapSnapY -Y -100 -Scale 1 -Centers $c
        (& $script:CutAt $y 1 $c) | Should -Be 0
        [math]::Abs($y - (-100)) | Should -BeLessOrEqual 58
        # The same at the 84 % floor the map opens at.
        $y84 = Get-MspkiGuiMapSnapY -Y -88 -Scale 0.84 -Centers $c
        (& $script:CutAt $y84 0.84 $c) | Should -Be 0
    }
    It 'tries every node, because the columns of the map have different rows' {
        # Two columns whose rows are offset by 29 px: an offset that suits one column must suit the other too.
        $c = [double[]]@(66, 124, 182, 240, 95, 153, 211, 269, 400)
        foreach ($start in -60, -75, -90, -110, -131, -150) {
            $y = Get-MspkiGuiMapSnapY -Y $start -Scale 1 -Centers $c
            (& $script:CutAt $y 1 $c) | Should -BeLessOrEqual (& $script:CutAt $start 1 $c) -Because "start $start"
        }
        # Where a clean offset exists within reach, it is found.
        $two = [double[]]@(66, 182, 298, 124, 240)
        $y = Get-MspkiGuiMapSnapY -Y -100 -Scale 1 -Centers $two
        (& $script:CutAt $y 1 $two) | Should -Be 0
    }
    It 'never opens below the map''s own top and never moves the first CA out of view' {
        $c = [double[]]@(20, 78, 136)
        $y = Get-MspkiGuiMapSnapY -Y 2 -Scale 1 -Centers $c -MaxY 8
        $y | Should -BeLessOrEqual 8
        # The first CA (its top at 150) is in view at -100; an offset that would move it above the view is not taken.
        $c2 = [double[]]@(124, 176, 300)
        $y2 = Get-MspkiGuiMapSnapY -Y -100 -Scale 1 -Centers $c2 -KeepTop 150
        ($y2 + 150) | Should -BeGreaterOrEqual 0
    }
}

Describe 'V2-09: the minimap sits where it covers no object' {
    It 'keeps its usual corner (bottom right) while that corner is free' {
        Get-MspkiGuiMiniMapCorner -ViewWidth 900 -ViewHeight 500 -Rects @() | Should -Be 'BottomRight'
        Get-MspkiGuiMiniMapCorner -ViewWidth 900 -ViewHeight 500 -Rects ([double[]]@(40, 40, 260, 88)) | Should -Be 'BottomRight'
    }
    It 'moves to the next free corner when an object (its icon or its label) is under it' {
        # A label at the right edge, low down: the 125 % case of VERIFY-2.
        $label = [double[]]@(760, 400, 890, 448)
        Get-MspkiGuiMiniMapCorner -ViewWidth 900 -ViewHeight 500 -Rects $label | Should -Be 'BottomLeft'
        $two = [double[]]@(760, 400, 890, 448, 20, 420, 200, 468)
        Get-MspkiGuiMiniMapCorner -ViewWidth 900 -ViewHeight 500 -Rects $two | Should -Be 'TopLeft'
        $three = $two + [double[]]@(30, 30, 180, 78)
        Get-MspkiGuiMiniMapCorner -ViewWidth 900 -ViewHeight 500 -Rects $three | Should -Be 'TopRight'
    }
    It 'answers with no corner when every corner would cover an object, and for a view with no size' {
        $all = [double[]]@(760, 400, 890, 448, 20, 420, 200, 468, 30, 30, 180, 78, 740, 30, 880, 78)
        Get-MspkiGuiMiniMapCorner -ViewWidth 900 -ViewHeight 500 -Rects $all | Should -Be ''
        Get-MspkiGuiMiniMapCorner -ViewWidth 0 -ViewHeight 0 -Rects @() | Should -Be ''
    }
    It 'keeps a small gap: an object that only touches the minimap''s edge still counts as covered' {
        # The minimap's box at the bottom right of a 900 x 500 view is 702..888 by 362..488; an object ending 3 px before it is too near.
        Get-MspkiGuiMiniMapCorner -ViewWidth 900 -ViewHeight 500 -Rects ([double[]]@(500, 400, 699, 448)) | Should -Be 'BottomLeft'
        Get-MspkiGuiMiniMapCorner -ViewWidth 900 -ViewHeight 500 -Rects ([double[]]@(400, 400, 690, 448)) | Should -Be 'BottomRight'
    }
}

Describe 'F15-1: a lookalike certificate is labelled as a lookalike leftover (D59)' {
    BeforeAll {
        $d = Read-MspkiGuiResults -Path (Join-Path $script:RepoRoot 'demo\world\alcyone-mixed-results.json')
        $certs = @($d.Graph.Entities | Where-Object { [string]$_.Type -eq 'CACertificate' })
        # The certificate of an issuing CA of the sample, copied as a lookalike: the same subject, another key, none of the CA's.
        $src = @($certs | Where-Object { [string]$_.Properties.Subject -ne [string]$_.Properties.Issuer -and [string]$_.Properties.CAName })[0]
        $script:OfCa = [string]$src.Properties.CAName
        $props = [ordered]@{}
        foreach ($p in $src.Properties.PSObject.Properties) { $props[$p.Name] = $p.Value }
        $props['CAName'] = ''; $props['Lifecycle'] = 'Historical'; $props['Generation'] = '1'; $props['Lookalike'] = $true; $props['LookalikeOf'] = $script:OfCa
        $look = [ordered]@{}
        foreach ($p in $src.PSObject.Properties) { $look[$p.Name] = $p.Value }
        $look['Id'] = 'cacert:LOOKALIKE0000000000000000000000000000000'; $look['Properties'] = [pscustomobject]$props
        $script:LookId = [string]$look['Id']
        $d.Graph.Entities = @($d.Graph.Entities) + @([pscustomobject]$look)
        $ix = New-MspkiGuiGraphIndex -Graph $d.Graph -Findings $d.Findings
        $st = @{}; foreach ($f in $d.Findings) { $st[[string]$f.Id] = [string]$f.Status }
        $script:Model = Get-MspkiGuiLifecycleModel -Index $ix -FindingStatus $st -Now (ConvertTo-MspkiGuiDateTime -Value $d.RunInfo.StartedUtc) -RunInfo $d.RunInfo
        $script:Row = @($script:Model.Groups | ForEach-Object { $_.Certs } | Where-Object { [string]$_.Id -eq $script:LookId })[0]
        $script:Group = @($script:Model.Groups | Where-Object { @($_.Certs | Where-Object { [string]$_.Id -eq $script:LookId }).Count -gt 0 })[0]
        $script:Picker = @(Get-MspkiGuiChainChoice -Index $ix)
        $script:Index = $ix
    }
    It 'names it a lookalike in the Timeline row: never a generation, never "replaced", never "role not confirmed"' {
        $script:Row | Should -Not -BeNullOrEmpty
        $script:Row.Label | Should -Be 'Lookalike certificate'
        $script:Row.Sub | Should -Match 'lookalike leftover'
        $script:Row.Sub | Should -Match ([regex]::Escape('not a certificate of ' + $script:OfCa))
        $script:Row.State | Should -Be 'Lookalike leftover'
        foreach ($t in $script:Row.Label, $script:Row.Sub, $script:Row.State, $script:Row.Tip) { $t | Should -Not -Match '(?i)generation \d|replaced|not confirmed' }
        $script:Row.Tip | Should -Match 'none of that CA''s keys'
        $script:Row.Current | Should -BeFalse
    }
    It 'keeps it out of the rows of the CA whose name it carries, in a group that says what it is' {
        $script:Group.Name | Should -Be ('Lookalike of ' + $script:OfCa)
        $own = @($script:Model.Groups | Where-Object { [string]$_.Name -eq $script:OfCa })[0]
        $own | Should -Not -BeNullOrEmpty
        @($own.Certs | Where-Object { [string]$_.Id -eq $script:LookId }).Count | Should -Be 0
    }
    It 'does not colour its dates as a deadline of the PKI' {
        $script:Row.CountdownTone | Should -Be 'Neutral'
    }
    It 'says what it is in the chain picker and on its card of the chain, and never "current"' {
        $pick = @($script:Picker | Where-Object { [string]$_.Id -eq $script:LookId })
        if ($pick.Count -gt 0) {
            $pick[0].Text | Should -Match 'lookalike leftover'
            $pick[0].Text | Should -Not -Match '(?i)\bcurrent\b|replaced'
        }
        $chain = Get-MspkiGuiChainModel -Index $script:Index -StartId $script:LookId -FindingStatus @{} -Now (Get-Date)
        $card = @($chain.Cards | Where-Object { [string]$_.Id -eq $script:LookId })[0]
        $card | Should -Not -BeNullOrEmpty
        $card.Sub | Should -Match 'Lookalike certificate'
        $card.Sub | Should -Not -Match '(?i)generation \d|replaced'
    }
    It 'says so on the CA certificate sheet: label, title, first line and the copied text' {
        $inv = [pscustomobject]@{ CACertificates = @(
                [pscustomobject]@{ Thumbprint = 'AA11'; CAName = 'Example-Sub-CA2'; Lifecycle = 'Current'; Lookalike = $false; LookalikeOf = ''; Sources = @('AD:AIA'); Info = [pscustomobject]@{ Subject = 'CN=Example-Sub-CA2, DC=example, DC=test'; Issuer = 'CN=Example-Root-CA2'; NotBefore = '2026-01-01T00:00:00Z'; NotAfter = '2031-01-01T00:00:00Z' } }
                [pscustomobject]@{ Thumbprint = 'BB22'; CAName = ''; Lifecycle = 'Historical'; Lookalike = $true; LookalikeOf = 'Example-Sub-CA2'; Sources = @('AD:NTAuthCertificates'); Info = [pscustomobject]@{ Subject = 'CN=Example-Sub-CA2, DC=example, DC=test'; Issuer = 'CN=Somewhere Else'; NotBefore = '2026-06-01T00:00:00Z'; NotAfter = '2027-06-01T00:00:00Z' } }
            ) }
        $sheet = Get-MspkiGuiCaCertSheet -Inventory $inv -Thumbprint 'BB22'
        $sheet.Label | Should -Be 'Lookalike certificate'
        $sheet.Title | Should -Be 'Lookalike of Example-Sub-CA2'
        $sheet.Intro | Should -Match 'none of that CA''s keys'
        @($sheet.Sections)[0].Title | Should -Match 'lookalike leftover'
        @($sheet.Sections)[0].Title | Should -Not -Match 'replaced'
        $sheet.CopyText | Should -Match 'not a certificate of Example-Sub-CA2'
        # The CA's own sheet does not list the lookalike and keeps its words.
        $own = Get-MspkiGuiCaCertSheet -Inventory $inv -Thumbprint 'AA11'
        $own.Label | Should -Be 'CA certificate'
        @($own.Sections).Count | Should -Be 1
    }
    It 'reads the mark from an entity of the graph and from an inventory entry alike, and says nothing for a real certificate' {
        Get-MspkiGuiLookalikeOf -Entity ([pscustomobject]@{ Properties = [pscustomobject]@{ Lookalike = 'True'; LookalikeOf = 'Example-Sub-CA' } }) | Should -Be 'Example-Sub-CA'
        Get-MspkiGuiLookalikeOf -Entity ([pscustomobject]@{ Lookalike = $true; LookalikeOf = 'Example-Sub-CA' }) | Should -Be 'Example-Sub-CA'
        Get-MspkiGuiLookalikeOf -Entity ([pscustomobject]@{ Name = 'CN=Example-Sub-CA, DC=example, DC=test'; Properties = [pscustomobject]@{ Lookalike = $true; LookalikeOf = '' } }) | Should -Be 'Example-Sub-CA'
        Get-MspkiGuiLookalikeOf -Entity ([pscustomobject]@{ Properties = [pscustomobject]@{ Lookalike = $false; LookalikeOf = 'x' } }) | Should -Be ''
        Get-MspkiGuiLookalikeOf -Entity ([pscustomobject]@{ Properties = [pscustomobject]@{ Lifecycle = 'Current' } }) | Should -Be ''
        Get-MspkiGuiLookalikeLabel -Entity $null | Should -BeNullOrEmpty
    }
}

Describe 'D69 in the window: a line that says an account needs rights names the exact right and the host or CA' {
    BeforeAll {
        $script:HostName = 'sub-ca02.corp.example.test'
        $script:NeedsFinding = [pscustomobject]@{
            Id = 'F-R1'; Category = 'CA'; Status = 'Skipped'; StatusCode = 'PERMISSION_DENIED'; Severity = 'None'; Target = 'Example-Sub-CA2'; Sources = @('CAHost:WMI:StdRegProv'); Confidence = 'Confirmed'; Evidence = @()
            Message = ('Needs rights: the CA-side settings of Example-Sub-CA2 (auditing, policy flags) were not read: the CA host {0} refused this account remote management (WinRM) access. Reading them needs local Administrators on {0}.' -f $script:HostName)
            Notes = ''
        }
        $script:Exact = '(local Administrators on [A-Za-z0-9][\w.-]+|the Read permission on the CA \S|CA Administrator on \S)'
    }
    It 'uses the engine''s own words for every kind of right, with and without a name' {
        # LAB-7: the kinds come from the engine's own list, so a kind added there is asked for here. The window's copy is also run where the
        # module is not loaded (a pure test, the map worker), and the reader of rights must find each phrase in a sentence.
        $kinds = @((Get-Command Get-MspkiRightPhrase).Parameters['Kind'].Attributes | Where-Object { $_ -is [System.Management.Automation.ValidateSetAttribute] } | ForEach-Object { $_.ValidValues })
        $kinds.Count | Should -BeGreaterThan 3
        $ps = [powershell]::Create(); [void]$ps.AddScript([System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1')), $false); [void]$ps.Invoke(); $ps.Commands.Clear()
        $bare = { param([hashtable]$P) [void]$ps.AddCommand('Get-MspkiGuiRightPhrase').AddParameters($P); $r = @($ps.Invoke()); $ps.Commands.Clear(); [string]$r[0] }
        try {
            foreach ($k in $kinds) {
                foreach ($p in @{ Kind = $k; Name = 'Example-Sub-CA2' }, @{ Kind = $k }, @{ Kind = $k; Name = 'CN=Enrollment Services,CN=Public Key Services,DC=corp,DC=example,DC=test'; Role = 'dc01.corp.example.test' }) {
                    $want = Get-MspkiRightPhrase @p
                    Get-MspkiGuiRightPhrase @p | Should -Be $want
                    & $bare $p | Should -Be $want -Because ('without the module: ' + $k)
                }
                $said = Get-MspkiRightPhrase -Kind $k -Name 'Example-Sub-CA2' -Role 'dc01.corp.example.test'
                Get-MspkiGuiRightFromFinding -Finding ([pscustomobject]@{ Message = ('Could not check it. It needs {0}.' -f $said); Notes = ''; Evidence = @() }) | Should -Be $said -Because $k
            }
        }
        finally { $ps.Dispose() }
        Get-MspkiGuiRightPhrase -Kind LocalAdmin -Role 'the CA host' | Should -Be (Get-MspkiRightPhrase -Kind LocalAdmin -Role 'the CA host')
        # The directory kind names an object with commas in it; the summary of what is missing then names it too.
        $dn = 'the Read permission on CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test in Active Directory, through the domain controller dc01.corp.example.test'
        Get-MspkiGuiGapNeedText -Findings @([pscustomobject]@{ StatusCode = 'NOT_TESTED'; Message = ('Could not check whose it is: the Enterprise CAs were not all read. It needs {0}.' -f $dn); Notes = ''; Evidence = @() }) | Should -Be ('needed: ' + $dn)
    }
    It 'reads the exact right out of a finding''s own words (message, notes, evidence)' {
        Get-MspkiGuiRightFromFinding -Finding $script:NeedsFinding | Should -Be ('local Administrators on ' + $script:HostName)
        Get-MspkiGuiRightFromFinding -Finding ([pscustomobject]@{ Message = 'x'; Notes = 'Needed: the Read permission on the CA Example Sub CA 2 (CA console > Properties > Security), which CA administrators have.'; Evidence = @() }) | Should -Be 'the Read permission on the CA Example Sub CA 2'
        Get-MspkiGuiRightFromFinding -Finding ([pscustomobject]@{ Message = 'x'; Notes = ''; Evidence = @('Reading it needs local Administrators on the CA host, or its service manager is not reachable') }) | Should -Be 'local Administrators on the CA host'
        Get-MspkiGuiRightFromFinding -Finding ([pscustomobject]@{ Message = 'The CRL has expired.'; Notes = ''; Evidence = @() }) | Should -Be ''
        Get-MspkiGuiRightFromFinding -Finding $null | Should -Be ''
    }
    It 'names the right of each kind of read: a CA host, an NDES host, a web server, the CA and its database' {
        Get-MspkiGuiRightNeed -Method 'CAHost:ServiceState' -HostName $script:HostName | Should -Be ('local Administrators on ' + $script:HostName)
        Get-MspkiGuiRightNeed -Method 'CAHost:Configuration' | Should -Be 'local Administrators on the CA host'
        Get-MspkiGuiRightNeed -Method 'NdesHost:Configuration' -HostName 'ndes01.example.test' | Should -Be 'local Administrators on ndes01.example.test'
        Get-MspkiGuiRightNeed -Method 'WebHost:IisState' -HostName 'web01.example.test' | Should -Be 'local Administrators on web01.example.test'
        Get-MspkiGuiRightNeed -Method 'CA:CertificateAuthority.View' -CaName 'Example-Sub-CA2' | Should -Be 'the Read permission on the CA Example-Sub-CA2'
        Get-MspkiGuiRightNeed -Method 'CA:GetCAProperty' -CaName 'Example-Sub-CA2' | Should -Be 'the Read permission on the CA Example-Sub-CA2'
        Get-MspkiGuiRightNeed -Method 'AD:PublicKeyServices' | Should -Match 'Public Key Services'
        Get-MspkiGuiRightNeed -Method 'Local:EventLog' | Should -Be ''
    }
    It 'says the right and the host in the state of a CA whose settings were not read (the pill and the Objects row)' {
        $pill = Get-MspkiGuiCaStatusPill -Findings @() -NeedsRights -RightText ('local Administrators on ' + $script:HostName)
        $pill.Text | Should -Match ([regex]::Escape('needs local Administrators on ' + $script:HostName))
        $pill.Text | Should -Not -Match 'needs rights'
        # Without the finding's words the phrase still names the right and the role of the host: never just "rights".
        (Get-MspkiGuiCaStatusPill -Findings @() -NeedsRights).Text | Should -Match 'needs local Administrators on the CA host'
    }
    It 'says the right and the CA where a CA refused the read of its database (issued certificates)' {
        $s = Get-MspkiGuiIssuedCaState -Status 'PermissionDenied' -CaName 'Example-Sub-CA2'
        $s.Text | Should -Match 'the Read permission on the CA Example-Sub-CA2'
        (Get-MspkiGuiRetireGap -Line 'The list of issued certificates was not read (PermissionDenied)' -CaName 'Example-Sub-CA2').Action | Should -Match 'the Read permission on the CA Example-Sub-CA2'
        (Get-MspkiGuiRetireGap -Line 'The list of issued certificates was not read (PermissionDenied)').Action | Should -Match 'the Read permission on this CA'
    }
    It 'says what the unread checks need in the score lines: the right and the host, never "more rights"' {
        $t = Get-MspkiGuiGapNeedText -Findings @($script:NeedsFinding)
        $t | Should -Be ('needed: local Administrators on ' + $script:HostName)
        $u = [pscustomobject]@{ Message = 'Not read: the CA database reader is not installed on this computer.'; Notes = ''; Evidence = @(); StatusCode = 'UNSUPPORTED' }
        Get-MspkiGuiGapNeedText -Findings @($script:NeedsFinding, $u) | Should -Be ('needed: local Administrators on {0}; 1 not supported on this computer' -f $script:HostName)
        Get-MspkiGuiGapNeedText -Findings @() | Should -Not -Match '(?i)more rights'
    }
    It 'gives "Ask the PKI owner" the right the check needs when its finding names one' {
        $f = [pscustomobject]@{ Status = 'Error'; Category = 'CA'; StatusCode = 'ERROR'; Message = 'The read stopped. Reading it needs local Administrators on root-ca01.example.test.'; Notes = ''; Evidence = @() }
        $v = Get-MspkiGuiActionVerdict -Finding $f
        $v.Why | Should -Match 'local Administrators on root-ca01\.example\.test'
        $v.Why | Should -Not -Match 'the rights it needs'
    }
    It 'holds no vague rights wording in the window''s own texts' {
        # Strings only, as the PowerShell parser sees them (a comment may quote the old words), and the texts of the XAML.
        $strings = New-Object System.Collections.ArrayList
        foreach ($file in @(Get-ChildItem -LiteralPath $script:GuiFolder -Filter '*.ps1' | Where-Object { $_.Name -ne 'GuiSnapshot.ps1' })) {
            $tokens = $null; $errors = $null
            [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
            foreach ($t in $tokens) { if ($t -is [System.Management.Automation.Language.StringToken]) { [void]$strings.Add([string]$t.Value) } }
        }
        foreach ($m in [regex]::Matches($script:Xaml, '(?:Text|ToolTip|Content|AutomationProperties\.Name)="[^"]*"')) { [void]$strings.Add($m.Value) }
        $strings.Count | Should -BeGreaterThan 2000
        foreach ($bad in 'more rights', 'the rights it needs', 'needs rights on that host', 'a user who may read the CA', 'an account that may read this CA', '^needs rights$', 'some local checks on a CA server need them', 'may not read it, then run again') {
            # Case matters: the state word "Needs rights" of a pill stands beside the line that names the right; the bare suffix
            # "needs rights" was the whole of what a CA's state said.
            @($strings | Where-Object { $_ -cmatch $bad }) | Should -BeNullOrEmpty -Because $bad
        }
    }
}
