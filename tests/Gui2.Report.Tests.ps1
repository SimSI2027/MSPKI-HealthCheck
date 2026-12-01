# GUI-2 B6 (REQUIREMENTS FS-01, FS-02 for report.html; docs/GUI-DESIGN.md section 12.6): a finding with a proven fix script shows it in
# the report, in the report's own style, with the same information in the same order as the window's fix-script screen; the report's
# summary and the window's executive summary say how many findings have one. The report is text: it holds no way to run a script.
# Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Mod = Get-Module MspkiHealthCheck
    $script:Recorded = @((Get-Content -LiteralPath (Join-Path $script:RepoRoot 'tests\fixtures\fix-findings.json') -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
    $script:Finding = {
        param([string]$Entry, [string]$Id = 'F-0042')
        $r = @($script:Recorded | Where-Object { $_.Entry -eq $Entry })[0]
        & $script:Mod {
            param($r, $id)
            $f = New-MspkiFinding -Category ([string]$r.Category) -Target ([string]$r.Target) -Status ([string]$r.Status) -StatusCode ([string]$r.StatusCode) -Message ([string]$r.Message) -Sources @('Test') -Confidence Confirmed
            $f.Id = $id
            # The finding goes through the engine's own diagnosis (no topic is planted): the report must find the script from that.
            $f
        } $r $Id
    }
    $script:Html = { param($f) & $script:Mod { param($x) ConvertTo-MspkiHtmlFinding -Finding $x } $f }
    $script:Run = [pscustomobject]@{ Forest = 'corp.example.test'; Domain = 'corp.example.test'; StartedUtc = '2026-11-30T10:00:00Z'; Tool = 'MSPKI Health Check'; ToolVersion = '0.1.0'; Completed = $true }
}

Describe 'B6: a proven fix script in report.html' {
    It 'shows the block for a finding that has one, with every part in the order of the fix-script screen' {
        $h = [string](& $script:Html (& $script:Finding 'RP-12'))
        $h | Should -Match '<div class="fx"'
        $order = @('Proven fix script', 'Why it happens', 'Why the fix works', 'What the script refuses to do', 'Risk and impact', 'Rights needed', 'Where to run it', 'Values', 'Run it like this', 'The script (', 'How to verify', 'How to undo', 'Proven in a lab on', 'A proof in a lab is not a guarantee')
        $at = -1
        foreach ($o in $order) { $i = $h.IndexOf($o, [math]::Max(0, $at)); $i | Should -BeGreaterThan $at -Because $o; $at = $i }
        # Risk and restart stand before the script; the script is whole, as text.
        $h.IndexOf('risk</span>') | Should -BeLessThan $h.IndexOf('<pre class="fxs">')
        $h | Should -Match 'Remove a published template name that has no template object'
        $h | Should -Match 'RP-12'
        $h | Should -Match '1 value left to fill: TemplateName\.'
        $h | Should -Match '&lt;REPLACE-ME:TemplateName&gt;'
        $h | Should -Match "-CaName &#39;Example-Sub-CA&#39;|-CaName 'Example-Sub-CA'"
        $h | Should -Match '# 1\. Precheck'
        $h | Should -Match 'From this finding'
        $h | Should -Match 'You must fill this'
        $h | Should -Match 'Script default'
    }
    It 'escapes the script text: nothing in it becomes markup' {
        $h = [string](& $script:Html (& $script:Finding 'RP-12'))
        $pre = [regex]::Match($h, '(?s)<pre class="fxs">(.*?)</pre>').Groups[1].Value
        $pre | Should -Not -BeNullOrEmpty
        $pre | Should -Not -Match '<(?!/?(?:pre)\b)[a-zA-Z#]'
        $pre | Should -Match '&lt;#'
        # The report stays one offline file with no way to act on the script: no button, link or handler around it.
        $block = [regex]::Match($h, '(?s)<div class="fx".*?</div>\s*(?=<h4>Remediation|<h4>Notes|</div></details>)').Value
        $block | Should -Not -Match '(?i)<button|<a\s|onclick|href=|<script'
    }
    It 'marks the finding in its summary row and makes it findable with the report''s search' {
        $h = [string](& $script:Html (& $script:Finding 'RP-12'))
        $h | Should -Match '<span class="chip fxc">Proven fix script</span>'
        $h | Should -Match 'data-fix="1"'
        $h | Should -Match 'data-search="[^"]*proven fix script'
    }
    It 'shows no block for a finding without a proven script, and none for a pass' {
        $plain = & $script:Mod { $f = New-MspkiFinding -Category CA -Target 'Example-Sub-CA' -Status Fail -StatusCode 'OBJECT_EXPIRED' -Message 'The CA certificate has expired.' -Sources @('Test') -Confidence Confirmed; $f.Id = 'F-0001'; $f }
        $h = [string](& $script:Html $plain)
        $h | Should -Not -Match '<div class="fx"'
        $h | Should -Match 'data-fix="0"'
        $pass = & $script:Mod { $f = New-MspkiFinding -Category CA -Target 'Example-Sub-CA' -Status Pass -StatusCode 'OK' -Message 'Fine.' -Sources @('Test') -Confidence Confirmed; $f.Id = 'F-0002'; $f }
        [string](& $script:Html $pass) | Should -Not -Match '<div class="fx"'
    }
    It 'says in the summary of the report how many findings have a proven fix script' {
        $two = @((& $script:Finding 'RP-12' 'F-0010'), (& $script:Finding 'RP-01' 'F-0011'))
        $html = & $script:Mod { param($run, $fs) Get-MspkiReportHtml -RunInfo $run -Inventory $null -Findings $fs -ExitCode 4 } $script:Run $two
        $html | Should -Match '<p class="fxsum">2 findings have a proven fix script'
        $one = & $script:Mod { param($run, $fs) Get-MspkiReportHtml -RunInfo $run -Inventory $null -Findings $fs -ExitCode 4 } $script:Run @($two[0])
        $one | Should -Match '<p class="fxsum">1 finding has a proven fix script'
        $none = & $script:Mod { param($run) Get-MspkiReportHtml -RunInfo $run -Inventory $null -Findings @() -ExitCode 0 } $script:Run
        $none | Should -Match '<p class="fxsum">No finding of this run has a proven fix script\.'
    }
}

Describe 'B6: the executive summary of the window' {
    BeforeAll {
        foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiMission.ps1', 'GuiSummary.ps1', 'GuiFix.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
        $script:Score = [pscustomobject]@{ HasScore = $true; Score = 80; Band = 'Needs attention'; BandTone = 'Warn'; Partial = $false; Reason = ''; Areas = @(); HeldDownBy = '' }
    }
    It 'says how many findings have a proven fix script, and says so when none has' {
        $h = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:Score -Forest 'corp.example.test' -FixScripts 3
        $h | Should -Match '3 findings have a proven fix script'
        $h | Should -Match 'never runs'
        (ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:Score -Forest 'corp.example.test' -FixScripts 1) | Should -Match '1 finding has a proven fix script'
        (ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:Score -Forest 'corp.example.test' -FixScripts 0) | Should -Match 'No finding of this run has a proven fix script'
        # Not known (the window has not worked it out yet): the line is left out rather than guessed.
        (ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:Score -Forest 'corp.example.test') | Should -Not -Match 'proven fix script'
    }
}
