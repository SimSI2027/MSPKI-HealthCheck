# The testers' release (tools\dev\New-MspkiRelease.ps1): reproducible, only what testers need, stamped, and its content checks catch
# what must never ship. Builds into TestDrive from the commit at HEAD, with a planted name map (example names only); example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $script:Tool = Join-Path $script:RepoRoot 'tools\dev\New-MspkiRelease.ps1'
    $script:Map = Join-Path $TestDrive 'NAME-MAP.txt'
    # The guard needs a map; this one holds a planted name that no file in the repository contains.
    [System.IO.File]::WriteAllText($script:Map, "# test map`nplantedrealname7 => host-a`n")
    $script:Build = { param($Out) & powershell.exe -NoProfile -File $script:Tool -Version '0.1.0-test2' -OutFolder $Out -NameMap $script:Map 2>&1 | Out-String }
    $script:Check = { param($Zip) $o = & powershell.exe -NoProfile -File $script:Tool -CheckZip $Zip -NameMap $script:Map 2>&1 | Out-String; [pscustomobject]@{ Out = $o; Code = $LASTEXITCODE } }
    $script:Entries = { param($Zip) $z = [System.IO.Compression.ZipFile]::OpenRead($Zip); try { @($z.Entries | ForEach-Object { $_.FullName }) } finally { $z.Dispose() } }
    # A copy of a zip with one entry added (a planted problem).
    $script:Plant = {
        param($From, $To, $Entry, [string]$Text)
        Copy-Item -LiteralPath $From -Destination $To
        $z = [System.IO.Compression.ZipFile]::Open($To, [System.IO.Compression.ZipArchiveMode]::Update)
        try { $e = $z.CreateEntry($Entry); $w = New-Object System.IO.StreamWriter($e.Open()); try { $w.Write($Text) } finally { $w.Dispose() } } finally { $z.Dispose() }
    }
    $script:OutA = Join-Path $TestDrive 'a'; $script:OutB = Join-Path $TestDrive 'b'
    $script:LogA = & $script:Build $script:OutA
    $script:LogB = & $script:Build $script:OutB
    $script:ZipA = Join-Path $script:OutA 'MSPKI-HealthCheck-v0.1.0-test2.zip'
}

Describe 'Release zip for test round 1 (tools\dev\New-MspkiRelease.ps1)' {
    It 'builds the zip and SHA256SUMS, and the same commit gives the same bytes' {
        $script:ZipA | Should -Exist -Because $script:LogA
        $sumA = [System.IO.File]::ReadAllText((Join-Path $script:OutA 'SHA256SUMS'))
        $sumB = [System.IO.File]::ReadAllText((Join-Path $script:OutB 'SHA256SUMS'))
        $sumA | Should -Match '^[0-9a-f]{64}  MSPKI-HealthCheck-v0\.1\.0-test2\.zip\n$'
        $sumB | Should -Be $sumA -Because 'the build is reproducible'
        $sumA.Substring(0, 64) | Should -Be ((Get-FileHash -LiteralPath $script:ZipA -Algorithm SHA256).Hash.ToLowerInvariant())
    }

    # FIX-6 (AUDIT-6A A6A-19): with the user guide and the changelog, which the testers' page links.
    It 'holds only what testers need: entry scripts, src, README, TESTING, TEST-ROUND-1, USER-GUIDE, CHANGELOG and the example results' {
        $e = @(& $script:Entries $script:ZipA)
        foreach ($need in @('Invoke-MspkiHealthCheck.ps1', 'Start-MspkiHealthCheckGui.ps1', 'README.md', 'docs/TESTING.md', 'docs/TEST-ROUND-1.md', 'docs/USER-GUIDE.md', 'docs/CHANGELOG.md', 'docs/HOWTO/watch-list.md', 'tests/fixtures/demo-results.json', 'src/MspkiHealthCheck.psd1', 'src/Gui/MainWindow.xaml', 'src/BuildInfo.psd1', 'src/Knowledge/MigrationRunbook.psd1', 'LICENSE')) {
            $e | Should -Contain ('MSPKI-HealthCheck/' + $need)
        }
        @($e | Where-Object { $_ -match '/(tests/(?!fixtures/demo-results\.json$)|tools/|site/|out/|private/|ref/|demo/|\.github/)' -and $_ -ne 'MSPKI-HealthCheck/site/assets/media/discovery.gif' }) | Should -BeNullOrEmpty
        @($e | Where-Object { $_ -match '\.Tests\.ps1$' }) | Should -BeNullOrEmpty
        @($e | Where-Object { $_ -notmatch '^MSPKI-HealthCheck/' }) | Should -BeNullOrEmpty
    }

    It 'stamps the version and the commit in src\BuildInfo.psd1, which the window reads for Ctrl+K About' {
        $x = Join-Path $TestDrive 'x'
        [System.IO.Compression.ZipFile]::ExtractToDirectory($script:ZipA, $x)
        $d = Import-PowerShellDataFile -LiteralPath (Join-Path $x 'MSPKI-HealthCheck\src\BuildInfo.psd1')
        $d.Version | Should -Be '0.1.0-test2'
        $d.Commit | Should -Be ((& git -C $script:RepoRoot rev-parse HEAD) | Out-String).Trim()
        . (Join-Path $script:RepoRoot 'src\Gui\GuiView.ps1')
        (Get-MspkiGuiBuildInfo -SrcRoot (Join-Path $x 'MSPKI-HealthCheck\src') -ModuleVersion '0.1.0').Version | Should -Be '0.1.0-test2'
    }

    It 'the content check passes the real zip and catches <What>' -TestCases @(
        @{ What = 'a test file'; Entry = 'MSPKI-HealthCheck/tests/Extra.Tests.ps1'; Text = '# x'; Expect = 'not allowed' }
        @{ What = 'a developer tool'; Entry = 'MSPKI-HealthCheck/tools/dev/x.ps1'; Text = '# x'; Expect = 'not allowed' }
        @{ What = 'a name from the private map'; Entry = 'MSPKI-HealthCheck/src/Notes.md'; Text = 'seen on PlantedRealName7 today'; Expect = 'name guard' }
        @{ What = 'a host that is not reserved'; Entry = 'MSPKI-HealthCheck/src/Notes.md'; Text = ('see pki01.sample' + '.local'); Expect = 'host name' }
        @{ What = 'a private key'; Entry = 'MSPKI-HealthCheck/src/k.pfx'; Text = 'x'; Expect = 'private-key file' }
        @{ What = 'forbidden code'; Entry = 'MSPKI-HealthCheck/src/Model/Extra.ps1'; Text = ('Invoke-' + 'Expression $x'); Expect = 'forbidden pattern' }
        # DAY-3 D73: the runbook data exception is for src/Knowledge/MigrationRunbook.psd1 only, and for certutil and service changes only.
        @{ What = 'certutil in a file of the runbook''s name elsewhere'; Entry = 'MSPKI-HealthCheck/src/Model/MigrationRunbook.psd1'; Text = "@{ X = 'certutil -crl' }"; Expect = 'forbidden pattern "certutil"' }
        @{ What = 'a service change in another knowledge file'; Entry = 'MSPKI-HealthCheck/src/Knowledge/Migration.Extra.psd1'; Text = "@{ X = 'Restart-Service CertSvc' }"; Expect = 'forbidden pattern "service changes"' }
        @{ What = 'a non-exempt pattern in the runbook data'; Entry = 'MSPKI-HealthCheck/src/Knowledge/MigrationRunbook.psd1'; Text = "@{ X = 'Set-ItemProperty x' }"; Expect = 'forbidden pattern "registry writes"' }
        # NIGHT-4 (D80): only the linked records may name the developer folder; any other page or code may not.
        @{ What = 'a developer-folder reference outside the linked records'; Entry = 'MSPKI-HealthCheck/src/Notes.md'; Text = ('run tools' + '\dev\x.ps1 first'); Expect = 'a reference to tools\\dev' }
    ) {
        (& $script:Check $script:ZipA).Code | Should -Be 0
        $p = Join-Path $TestDrive ('planted-{0}.zip' -f [guid]::NewGuid().ToString('N'))
        & $script:Plant $script:ZipA $p $Entry $Text
        $r = & $script:Check $p
        $r.Code | Should -Be 1
        $r.Out | Should -Match $Expect
        $r.Out | Should -Not -Match 'plantedrealname7' -Because 'the guard never prints a name, only its shape'
    }

    # NIGHT-4 (owner decision D80): every document that README.md or the user guide links to is inside the zip. FIX-3C (D86): every file,
    # images and animations included, however the page names it (a link, a picture, or an HTML src or href).
    It 'holds every file that README.md or the user guide links to, images and animations included' {
        $z = [System.IO.Compression.ZipFile]::OpenRead($script:ZipA)
        try {
            $names = @($z.Entries | ForEach-Object { $_.FullName })
            $links = New-Object System.Collections.Generic.List[string]
            foreach ($page in @('MSPKI-HealthCheck/README.md', 'MSPKI-HealthCheck/docs/USER-GUIDE.md')) {
                $names | Should -Contain $page
                $sr = New-Object System.IO.StreamReader($z.GetEntry($page).Open())
                try { $text = $sr.ReadToEnd() } finally { $sr.Dispose() }
                $dir = $page.Substring(0, $page.LastIndexOf('/') + 1)
                foreach ($m in [regex]::Matches($text, '\]\(([^)#\s]+)|(?i:\b(?:src|href)\s*=\s*"([^"#]+))')) {
                    $t = $m.Groups[1].Value + $m.Groups[2].Value
                    if ($t -match '^(?i)(https?|mailto):') { continue }
                    $links.Add((($dir + $t) -replace '/[^/]+/\.\./', '/'))
                }
            }
        }
        finally { $z.Dispose() }
        $links.Count | Should -BeGreaterThan 5
        foreach ($l in @($links | Sort-Object -Unique)) { $names | Should -Contain $l -Because 'README.md or the user guide links it' }
        @($links | Where-Object { $_ -match '\.gif$' }).Count | Should -BeGreaterThan 0 -Because 'README.md shows an animation'
    }

    It 'ships the animation of README.md byte for byte, and nothing else of the site folder' {
        $z = [System.IO.Compression.ZipFile]::OpenRead($script:ZipA)
        try {
            @($z.Entries | Where-Object { $_.FullName -match '/site/' } | ForEach-Object { $_.FullName }) | Should -Be @('MSPKI-HealthCheck/site/assets/media/discovery.gif')
            $ms = New-Object System.IO.MemoryStream
            $s = $z.GetEntry('MSPKI-HealthCheck/site/assets/media/discovery.gif').Open(); try { $s.CopyTo($ms) } finally { $s.Dispose() }
        }
        finally { $z.Dispose() }
        $ms.Position = 0
        (Get-FileHash -InputStream $ms -Algorithm SHA256).Hash | Should -Be (Get-FileHash -LiteralPath (Join-Path $script:RepoRoot 'site\assets\media\discovery.gif') -Algorithm SHA256).Hash
    }

    It 'the content check catches a README link to <_> when it is not in the zip' -ForEach 'docs/NOT-SHIPPED.md', 'site/assets/not-shipped.png' {
        $link = $_
        $p = Join-Path $TestDrive ('readme-{0}.zip' -f [guid]::NewGuid().ToString('N'))
        Copy-Item -LiteralPath $script:ZipA -Destination $p
        $z = [System.IO.Compression.ZipFile]::Open($p, [System.IO.Compression.ZipArchiveMode]::Update)
        try {
            $old = $z.GetEntry('MSPKI-HealthCheck/README.md')
            $sr = New-Object System.IO.StreamReader($old.Open()); try { $text = $sr.ReadToEnd() } finally { $sr.Dispose() }
            $old.Delete()
            $w = New-Object System.IO.StreamWriter($z.CreateEntry('MSPKI-HealthCheck/README.md').Open())
            try { $w.Write($text + "`r`nSee [the notes]($link).`r`n") } finally { $w.Dispose() }
        }
        finally { $z.Dispose() }
        $r = & $script:Check $p
        $r.Code | Should -Be 1
        $r.Out | Should -Match ('README\.md links ' + [regex]::Escape($link))
    }
}
