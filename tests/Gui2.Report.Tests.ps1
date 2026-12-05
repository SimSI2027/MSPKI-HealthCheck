# GUI-2 B6 (REQUIREMENTS FS-01, FS-02 for report.html; docs/GUI-DESIGN.md section 12.6): a finding with a proven fix script shows it in
# the report, in the report's own style, with the same information in the same order as the window's fix-script screen; the report's
# summary and the window's executive summary say how many findings have one. The report is text: it holds no way to run a script.
# Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Mod = Get-Module MspkiHealthCheck
    $script:Recorded = @((Get-Content -LiteralPath (Join-Path $script:RepoRoot 'tests\fixtures\fix-findings.json') -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
    # FINISH-1 (owner decision D23): the report shows a script only for a cause the finding's run confirmed. -Cause stamps it as the
    # engine does (a retirement cause with its proof); without it the finding is as a run that confirmed nothing.
    $script:Finding = {
        param([string]$Entry, [string]$Id = 'F-0042', [string]$Cause = '')
        $r = @($script:Recorded | Where-Object { $_.Entry -eq $Entry })[0]
        & $script:Mod {
            param($r, $id, $cause)
            $f = New-MspkiFinding -Category ([string]$r.Category) -Target ([string]$r.Target) -RelatedCA 'Example-Sub-CA' -Status ([string]$r.Status) -StatusCode ([string]$r.StatusCode) -Message ([string]$r.Message) -Sources @('Test') -Confidence Confirmed
            $f.Id = $id
            # The finding goes through the engine's own diagnosis (no topic is planted): the report must find the script from that.
            if ($cause) {
                $proof = $null
                if ($cause -eq 'ca-installation-retired') { $proof = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example-Sub-CA' -CaAnswered $true -CaListsCertificate $false -InAia $false }
                Add-MspkiConfirmedCause -Finding $f -Cause $cause -Evidence 'The CA list and the template container were both read in this run.' -Proof $proof
            }
            $f
        } $r $Id $Cause
    }
    $script:Html = { param($f) & $script:Mod { param($x) ConvertTo-MspkiHtmlFinding -Finding $x } $f }
    $script:Run = [pscustomobject]@{ Forest = 'corp.example.test'; Domain = 'corp.example.test'; StartedUtc = '2026-11-30T10:00:00Z'; Tool = 'MSPKI Health Check'; ToolVersion = '0.1.0'; Completed = $true }
}

Describe 'B6: a proven fix script in report.html' {
    It 'shows the block for a finding that has one, with every part in the order of the fix-script screen' {
        $h = [string](& $script:Html (& $script:Finding 'RP-12' 'F-0042' 'template-name-without-object'))
        $h | Should -Match '<div class="fx"'
        $order = @('Fix script for a confirmed cause', 'Repairs: A CA publishes a template name for which Active Directory holds no template object.', 'Confirmed by this run: The CA list and the template container were both read in this run.', 'Why it happens', 'Why the fix works', 'What the script refuses to do', 'Risk and impact', 'How to undo', 'What your security software may report', 'Rights needed', 'Where to run it', 'Values', 'Run it like this', 'The script (', 'How to verify', 'Proven in a lab on', 'A proof in a lab is not a guarantee')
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
        $h = [string](& $script:Html (& $script:Finding 'RP-12' 'F-0042' 'template-name-without-object'))
        $pre = [regex]::Match($h, '(?s)<pre class="fxs">(.*?)</pre>').Groups[1].Value
        $pre | Should -Not -BeNullOrEmpty
        $pre | Should -Not -Match '<(?!/?(?:pre)\b)[a-zA-Z#]'
        $pre | Should -Match '&lt;#'
        # The report stays one offline file with no way to act on the script: no button, link or handler around it.
        $block = [regex]::Match($h, '(?s)<div class="fx".*?</div>\s*(?=<h4>Remediation|<h4>Notes|</div></details>)').Value
        $block | Should -Not -Match '(?i)<button|<a\s|onclick|href=|<script'
    }
    It 'marks the finding in its summary row and makes it findable with the report''s search' {
        $h = [string](& $script:Html (& $script:Finding 'RP-12' 'F-0042' 'template-name-without-object'))
        $h | Should -Match '<span class="chip fxc">Fix script</span>'
        $h | Should -Match 'data-fix="1"'
        $h | Should -Match 'data-search="[^"]*fix script confirmed cause'
    }
    It 'shows no script for the same finding when its run confirmed no cause, and says so in one quiet line' {
        $h = [string](& $script:Html (& $script:Finding 'RP-12'))
        $h | Should -Match 'data-fix="0"'
        $h | Should -Not -Match '<pre class="fxs">|# 1\. Precheck|chip fxc'
        $h | Should -Match '<div class="fx fxq"><p><b>No fix script is offered for this finding\.</b> A script exists for one cause of this problem \(A CA publishes a template name for which Active Directory holds no template object\), but this run did not confirm that cause\. Follow the guided steps below to find the cause\.</p></div>'
    }
    It 'says "being revised" for a finding whose script is under revision, and prints nothing of that script' {
        $h = [string](& $script:Html (& $script:Finding 'RP-06'))
        $h | Should -Match '<div class="fx fxq"><p><b>No fix script is offered for this finding\.</b> A proven script for this problem is being revised\. Use the guided steps below\.</p></div>'
        $h | Should -Not -Match '<pre class="fxs">|RP-06|Fix-CaAudit|chip fxc'
        $h | Should -Match 'data-fix="0"'
    }
    It 'never prints a removal script: the cause, the proof and the risk, then the way to the window (owner decision D25)' {
        $h = [string](& $script:Html (& $script:Finding 'RP-04' 'F-0042' 'ca-installation-retired'))
        $h | Should -Match 'Fix script for a confirmed cause: Remove a leftover CA certificate of an earlier installation from NTAuth'
        $h | Should -Match 'Repairs: The certificate belongs to an earlier installation of a CA that now runs under the same name with another certificate\.'
        $h | Should -Match 'Confirmed by this run: '
        $h | Should -Match '<b>Removal script\.</b>'
        $h | Should -Match 'This report does not print a removal script\. Open this finding \(F-0042\) in the window: there you confirm in words that the earlier installation of Example-Sub-CA is retired, and only then can the script be copied or saved\. The tool never runs it\.'
        $h | Should -Not -Match '<pre class="fxs">|<pre class="fxr">|# 1\. Precheck|Fix-NtAuthLeftover\.ps1 -'
        $h | Should -Match 'data-fix="1"'
    }
    It 'shows no block for a finding without a script, and none for a pass' {
        $plain = & $script:Mod { $f = New-MspkiFinding -Category CA -Target 'Example-Sub-CA' -Status Fail -StatusCode 'OBJECT_EXPIRED' -Message 'The CA certificate has expired.' -Sources @('Test') -Confidence Confirmed; $f.Id = 'F-0001'; $f }
        $h = [string](& $script:Html $plain)
        $h | Should -Not -Match '<div class="fx"'
        $h | Should -Match 'data-fix="0"'
        $pass = & $script:Mod { $f = New-MspkiFinding -Category CA -Target 'Example-Sub-CA' -Status Pass -StatusCode 'OK' -Message 'Fine.' -Sources @('Test') -Confidence Confirmed; $f.Id = 'F-0002'; $f }
        [string](& $script:Html $pass) | Should -Not -Match '<div class="fx"'
    }
    It 'says in the summary of the report how many findings are offered a fix script, and counts nothing else' {
        # Two offered; one whose cause was not confirmed, one whose script is under revision: only the two are counted.
        $four = @((& $script:Finding 'RP-12' 'F-0010' 'template-name-without-object'), (& $script:Finding 'RP-01' 'F-0011' 'ca-service-stopped'), (& $script:Finding 'RP-12' 'F-0012'), (& $script:Finding 'RP-06' 'F-0013'))
        $html = & $script:Mod { param($run, $fs) Get-MspkiReportHtml -RunInfo $run -Inventory $null -Findings $fs -ExitCode 4 } $script:Run $four
        $html | Should -Match '<p class="fxsum">2 findings have a fix script for a cause this run confirmed'
        @([regex]::Matches($html, 'data-fix="1"')).Count | Should -Be 2
        @([regex]::Matches($html, '<pre class="fxs">')).Count | Should -Be 2
        $one = & $script:Mod { param($run, $fs) Get-MspkiReportHtml -RunInfo $run -Inventory $null -Findings $fs -ExitCode 4 } $script:Run @($four[0], $four[2], $four[3])
        $one | Should -Match '<p class="fxsum">1 finding has a fix script for a cause this run confirmed'
        $none = & $script:Mod { param($run, $fs) Get-MspkiReportHtml -RunInfo $run -Inventory $null -Findings $fs -ExitCode 4 } $script:Run @($four[2], $four[3])
        $none | Should -Match '<p class="fxsum">No finding of this run has a fix script: a script is offered only for a cause that the run itself confirmed\.'
        $none | Should -Not -Match 'proven fix script'
    }
}

Describe 'B6: the executive summary of the window' {
    BeforeAll {
        foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiMission.ps1', 'GuiSummary.ps1', 'GuiFix.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
        $script:Score = [pscustomobject]@{ HasScore = $true; Score = 80; Band = 'Needs attention'; BandTone = 'Warn'; Partial = $false; Reason = ''; Areas = @(); HeldDownBy = '' }
    }
    It 'says how many findings are offered a fix script, and says so when none is' {
        $h = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:Score -Forest 'corp.example.test' -FixScripts 3
        $h | Should -Match '3 findings have a fix script for a cause this run confirmed'
        $h | Should -Match 'never runs'
        (ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:Score -Forest 'corp.example.test' -FixScripts 1) | Should -Match '1 finding has a fix script for a cause this run confirmed'
        (ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:Score -Forest 'corp.example.test' -FixScripts 0) | Should -Match 'No finding of this run has a fix script: a script is offered only for a cause that the run itself confirmed'
        # Not known (the window has not worked it out yet): the line is left out rather than guessed.
        (ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:Score -Forest 'corp.example.test') | Should -Not -Match 'fix script'
    }
}
