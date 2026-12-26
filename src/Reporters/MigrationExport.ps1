#Requires -Version 5.1
# Migration Planner exports (NIGHT-2, MIG-1; design section 10): Markdown and HTML for people, JSON for tools, for the plan and for the
# before/after comparison. Writes only inside the run output folder (Write-MspkiOutputFile). The runbook commands appear as text in code
# blocks: the product never runs them.

function ConvertTo-MspkiMigrationMdText([string]$Text) {
    # A text as text in Markdown, whatever it holds: a name from the directory or from an imported file never becomes a tag, a link or an
    # emphasis, and "<NEW SERVER>" is not lost as an unknown tag. A backslash is doubled only where Markdown would read it as an escape.
    if (-not $Text) { return '' }
    $t = $Text -replace '\r?\n', ' '
    $t = [regex]::Replace($t, '\\(?=[!-/:-@\[-`{-~])', '\\')
    $t = [regex]::Replace($t, '[<>\[\]*|`]|(?<![A-Za-z0-9])_|_(?![A-Za-z0-9])|~(?=~)|&(?=#?[A-Za-z0-9]+;)', '\$0')
    return $t
}

function Get-MspkiMigrationEmptyText {
    # The sentence that stands in place of an empty part of a written plan.
    param([Parameter(Mandatory = $true)][ValidateSet('Facts', 'Addresses', 'Phase')][string]$Part)
    switch ($Part) {
        'Facts' { return 'No CA runs on this server, so there are no CA settings to list.' }
        'Addresses' { return 'No address inside certificates (CRL, CA certificate, OCSP) was found for this server.' }
        'Phase' { return 'Nothing to do in this phase.' }
    }
}

function ConvertTo-MspkiMigrationMarkdown {
    <#
    .SYNOPSIS
    The migration plan as Markdown: verdict and complexity, "Before you start, you'll need:", rules, facts with their evidence states,
    addresses, the runbook by phase (each step with machine, account, right, command, expected result, check and rollback point), the
    Migration view's sequence, and the learning cards.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Plan)
    $m = { param($t) ConvertTo-MspkiMigrationMdText ([string]$t) }
    $sb = New-Object System.Text.StringBuilder
    $ln = { param($t) [void]$sb.AppendLine([string]$t) }
    $wd = { param($kind, $v) Get-MspkiMigrationWord -Kind $kind -Value ([string]$v) }
    & $ln ('# Migration plan: replace {0}' -f (& $m $Plan.Subject.Label))
    & $ln ''
    & $ln ('Scenario: **{0}** ({1}). Target: {2}, {3} ({4}). Built {5} from the run of {6} as {7}{8}.' -f $Plan.Scenario, (& $m $Plan.Slice), (& $m $Plan.Target.Host), (& $m $Plan.Target.OS), (& $m $Plan.Target.State), $Plan.BuiltAt, (& $m $Plan.FromRun.StartedAt), (& $m $Plan.FromRun.UserContext), $(if ($Plan.FromRun.IsAdmin) { ' (administrator)' } else { ' (not an administrator)' }))
    & $ln ''
    # MIG-3 (D82): the offline-root evidence, labelled with its source computer and date (or why it was not used).
    $ore = $(if ($null -ne $Plan.PSObject.Properties['OfflineRootEvidence']) { $Plan.OfflineRootEvidence } else { $null })
    if ($null -ne $ore) { & $ln ('**Offline-root evidence: {0}** {1}' -f $(if ([string]$ore.State -eq 'Accepted') { & $m $ore.Label } else { 'not used' }), (& $m $ore.Note)); & $ln '' }
    $bf = $(if ($null -ne $Plan.PSObject.Properties['BeforeFile']) { $Plan.BeforeFile } else { $null })
    if ($null -ne $bf) { & $ln ('**Comparison with the run before the move: {0}.** {1}' -f $(if ([string]$bf.State -eq 'Read') { 'made' } else { 'not made' }), (& $m $bf.Reason)); & $ln '' }
    foreach ($l in @($Plan.Limits) + @($Plan.NotCovered)) { & $ln ('> ' + (& $m $l)) }
    foreach ($p in @($Plan.Plans)) {
        & $ln ''
        & $ln $(if ([string]$p.CA) { '## CA {0}' -f (& $m $p.CA) } else { '## Roles on this server: {0}' -f ((@($p.Roles | ForEach-Object { & $wd Role $_ })) -join ', ') })
        & $ln ''
        & $ln ('**Verdict: {0}.** Complexity: **{1}**{2}.' -f $p.Verdict.OverallText, $p.Verdict.ComplexityText, $(if (@($p.Verdict.Drivers).Count) { ' (' + (& $m ((@($p.Verdict.Drivers | ForEach-Object { $_.Driver })) -join '; ')) + ')' } else { ' (no driver applies)' }))
        if (@($p.Verdict.DriversNotKnown).Count) { & $ln ''; & $ln ('Partial evidence: not known: ' + (& $m ((@($p.Verdict.DriversNotKnown)) -join '; ')) + '.') }
        & $ln ''
        & $ln '| Component | Verdict |'; & $ln '|---|---|'
        foreach ($c in @($p.Verdict.Components)) { & $ln ('| {0} | {1} |' -f (& $m $c.Component), (& $m $c.VerdictText)) }
        & $ln ''
        & $ln ('### ' + $p.Runbook.BeforeYouStart.Title)
        & $ln ''
        & $ln '| Right | Where | Least-privilege alternative | Steps | Source |'; & $ln '|---|---|---|---|---|'
        foreach ($r in @($p.Runbook.BeforeYouStart.Rights)) { & $ln ('| {0} | {1} | {2} | {3} | {4}{5} |' -f (& $m $r.Right), (& $m $r.Where), (& $m $r.LeastPrivilege), ((@($r.Steps)) -join ', '), (& $m $r.Source), $(if ($r.Verified -ne 'yes') { ' (verify)' } else { '' })) }
        & $ln ''
        & $ln ('Machines: ' + (& $m ((@($p.Runbook.BeforeYouStart.Machines)) -join '; ')) + '.')
        & $ln ''
        & $ln '### Rules'
        & $ln ''
        & $ln '| Rule | Result | Message | Evidence state | Assigned to |'; & $ln '|---|---|---|---|---|'
        foreach ($r in @($p.Rules)) { & $ln ('| {0} {1} | {2} | {3} | {4} | |' -f $r.Rule, (& $m $r.Title), (& $wd Result $r.Result), (& $m $r.Message), (& $wd Evidence $r.EvidenceState)) }
        & $ln ''
        & $ln '### Facts'
        & $ln ''
        # LAB-7: a server without a CA has no CA settings, and often no address inside certificates: one sentence instead of an empty table.
        if (-not @($p.Facts).Count) { & $ln (Get-MspkiMigrationEmptyText -Part 'Facts') } else { & $ln '| Fact | Value | State | Source, right or reason |'; & $ln '|---|---|---|---|' }
        foreach ($f in @($p.Facts)) {
            $vt = Get-MspkiMigrationFactText -Fact $f
            & $ln ('| {0} | {1} | {2} | {3} |' -f (& $m $f.Name), (& $m $vt), (& $wd Evidence $f.State), (& $m $(if ($f.State -eq 'Inaccessible') { 'Needs ' + $f.Right } elseif ($f.Reason) { $f.Reason } else { $f.Source })))
        }
        & $ln ''
        & $ln '### Addresses'
        & $ln ''
        if (-not @($p.Addresses).Count) { & $ln (Get-MspkiMigrationEmptyText -Part 'Addresses') } else { & $ln '| Kind | Address | How it depends on this server | Live until |'; & $ln '|---|---|---|---|' }
        foreach ($a in @($p.Addresses)) { & $ln ('| {0} | {1} | {2}: {3} | {4} |' -f $a.Kind, (& $m $a.Url), (& $wd Address $a.Class), (& $m $a.ClassDetail), $(if ($a.LatestExpiry) { $a.LatestExpiry.Substring(0, 10) + ' (' + (& $wd Until $a.LatestExpiryState) + ')' } else { 'not known' })) }
        & $ln ''
        & $ln '### Runbook'
        & $ln ''
        & $ln ('> ' + (& $m $p.Runbook.Note))
        foreach ($ph in @($p.Runbook.Phases)) {
            & $ln ''
            & $ln ('#### {0}: {1}' -f $ph.Title, $ph.What)
            if (-not @($ph.Steps).Count) { & $ln ''; & $ln (Get-MspkiMigrationEmptyText -Part 'Phase') }
            foreach ($num in @($ph.Steps)) {
                $s = @($p.Runbook.Steps | Where-Object { $_.Number -eq $num })[0]
                & $ln ''
                & $ln ('**{0}. {1}** ({2})' -f $s.Number, (& $m $s.What), $s.Id)
                & $ln ''
                & $ln ('- Machine: {0}' -f (& $m $s.MachineText))
                & $ln ('- Account: {0} ({1})' -f (& $m $s.Account), $s.Context)
                foreach ($r in @($s.Rights)) { & $ln ('- Right needed: {0} on {1}. Least privilege: {2} Source: {3}{4}' -f (& $m $r.Right), (& $m $r.Where), (& $m $r.LeastPrivilege), (& $m $r.Source), $(if ($r.Verified -ne 'yes') { ' (verify)' } else { '' })) }
                & $ln ('- Why: {0}' -f (& $m $s.Why))
                if ($s.Command) { & $ln '- Command (documentation: run it yourself):'; & $ln ''; & $ln '```powershell'; & $ln $s.Command; & $ln '```'; & $ln '' } else { & $ln ('- By hand (this step has no command): {0}' -f (& $m $(if ($s.ByHand) { $s.ByHand } else { 'as described above.' }))) }
                & $ln ('- Expected: {0}' -f (& $m $s.Expected))
                & $ln ('- How to check: {0}' -f (& $m $s.Check))
                if ($s.RollbackPoint) { & $ln ('- Rollback point: {0}' -f (& $m $s.RollbackPoint)) }
            }
        }
        & $ln ''
        & $ln '### Migration view: step sequence'
        & $ln ''
        & $ln '| Step | Phase | What | Machine | What it touches |'; & $ln '|---|---|---|---|---|'
        $label = @{}; foreach ($nd in @($p.View.Nodes)) { $label[[string]$nd.Id] = [string]$nd.Label }
        foreach ($q in @($p.View.Sequence)) { & $ln ('| {0} | {1} | {2} | {3} | {4} |' -f $q.Number, (& $wd Phase $q.Phase), (& $m $q.What), (& $m $q.Machine), (& $m ((@($q.Nodes | ForEach-Object { $label[[string]$_] })) -join ', '))) }
    }
    & $ln ''
    & $ln '## Learning cards'
    foreach ($c in @($Plan.Cards)) { & $ln ''; & $ln ('**{0}.** {1}' -f (& $m $c.Title), (& $m $c.Text)) }
    return $sb.ToString()
}

function ConvertTo-MspkiMigrationHtml {
    <#
    .SYNOPSIS
    The migration plan as one standalone HTML page (no script, no external resource): the same content as the Markdown, every value
    escaped.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Plan)
    $e = { param($t) [System.Net.WebUtility]::HtmlEncode([string]$t) }
    $sb = New-Object System.Text.StringBuilder
    $a = { param($t) [void]$sb.Append([string]$t) }
    $wd = { param($kind, $v) Get-MspkiMigrationWord -Kind $kind -Value ([string]$v) }
    & $a ('<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Migration plan: {0}</title>' -f (& $e $Plan.Subject.Name))
    & $a '<style>body{font-family:Segoe UI,Arial,sans-serif;margin:24px;max-width:1200px;color:#1b1b1b}table{border-collapse:collapse;margin:8px 0;width:100%}th,td{border:1px solid #ccc;padding:4px 8px;text-align:left;vertical-align:top;font-size:13px}th{background:#f2f2f2}pre{background:#f6f8fa;padding:8px;white-space:pre-wrap}.v{font-weight:600}.muted{color:#555}.step{border-left:3px solid #4a6fa5;padding:4px 12px;margin:12px 0}</style></head><body>'
    & $a ('<h1>Migration plan: replace {0}</h1>' -f (& $e $Plan.Subject.Label))
    & $a ('<p class="muted">Scenario: {0} ({1}). Target: {2}, {3} ({4}). Built {5} from the run of {6} as {7}{8}.</p>' -f (& $e $Plan.Scenario), (& $e $Plan.Slice), (& $e $Plan.Target.Host), (& $e $Plan.Target.OS), (& $e $Plan.Target.State), (& $e $Plan.BuiltAt), (& $e $Plan.FromRun.StartedAt), (& $e $Plan.FromRun.UserContext), $(if ($Plan.FromRun.IsAdmin) { ' (administrator)' } else { ' (not an administrator)' }))
    $ore = $(if ($null -ne $Plan.PSObject.Properties['OfflineRootEvidence']) { $Plan.OfflineRootEvidence } else { $null })
    if ($null -ne $ore) { & $a ('<p><strong>Offline-root evidence: {0}</strong> {1}</p>' -f $(if ([string]$ore.State -eq 'Accepted') { & $e $ore.Label } else { 'not used' }), (& $e $ore.Note)) }
    $bf = $(if ($null -ne $Plan.PSObject.Properties['BeforeFile']) { $Plan.BeforeFile } else { $null })
    if ($null -ne $bf) { & $a ('<p><strong>Comparison with the run before the move: {0}.</strong> {1}</p>' -f $(if ([string]$bf.State -eq 'Read') { 'made' } else { 'not made' }), (& $e $bf.Reason)) }
    & $a '<ul>'; foreach ($l in @($Plan.Limits) + @($Plan.NotCovered)) { & $a ('<li>{0}</li>' -f (& $e $l)) }; & $a '</ul>'
    foreach ($p in @($Plan.Plans)) {
        & $a $(if ([string]$p.CA) { '<h2>CA {0}</h2>' -f (& $e $p.CA) } else { '<h2>Roles on this server: {0}</h2>' -f (& $e ((@($p.Roles | ForEach-Object { & $wd Role $_ })) -join ', ')) })
        & $a ('<p class="v">Verdict: {0}. Complexity: {1}.</p>' -f (& $e $p.Verdict.OverallText), (& $e $p.Verdict.ComplexityText))
        if (@($p.Verdict.Drivers).Count) { & $a '<ul>'; foreach ($d in @($p.Verdict.Drivers)) { & $a ('<li>{0}</li>' -f (& $e $d.Driver)) }; & $a '</ul>' }
        if (@($p.Verdict.DriversNotKnown).Count) { & $a ('<p class="muted">Partial evidence: not known: {0}.</p>' -f (& $e ((@($p.Verdict.DriversNotKnown)) -join '; '))) }
        & $a '<table><tr><th>Component</th><th>Verdict</th></tr>'
        foreach ($c in @($p.Verdict.Components)) { & $a ('<tr><td>{0}</td><td>{1}</td></tr>' -f (& $e $c.Component), (& $e $c.VerdictText)) }
        & $a '</table>'
        & $a ('<h3>{0}</h3><table><tr><th>Right</th><th>Where</th><th>Least-privilege alternative</th><th>Steps</th><th>Source</th></tr>' -f (& $e $p.Runbook.BeforeYouStart.Title))
        foreach ($r in @($p.Runbook.BeforeYouStart.Rights)) { & $a ('<tr><td>{0}</td><td>{1}</td><td>{2}</td><td>{3}</td><td>{4}{5}</td></tr>' -f (& $e $r.Right), (& $e $r.Where), (& $e $r.LeastPrivilege), (& $e ((@($r.Steps)) -join ', ')), (& $e $r.Source), $(if ($r.Verified -ne 'yes') { ' (verify)' } else { '' })) }
        & $a ('</table><p>Machines: {0}.</p>' -f (& $e ((@($p.Runbook.BeforeYouStart.Machines)) -join '; ')))
        & $a '<h3>Rules</h3><table><tr><th>Rule</th><th>Result</th><th>Message</th><th>Evidence state</th><th>Assigned to</th></tr>'
        foreach ($r in @($p.Rules)) { & $a ('<tr><td>{0} {1}</td><td>{2}</td><td>{3}</td><td>{4}</td><td></td></tr>' -f (& $e $r.Rule), (& $e $r.Title), (& $e (& $wd Result $r.Result)), (& $e $r.Message), (& $e (& $wd Evidence $r.EvidenceState))) }
        & $a '</table><h3>Facts</h3>'
        if (-not @($p.Facts).Count) { & $a ('<p>{0}</p><table>' -f (& $e (Get-MspkiMigrationEmptyText -Part 'Facts'))) } else { & $a '<table><tr><th>Fact</th><th>Value</th><th>State</th><th>Source, right or reason</th></tr>' }
        foreach ($f in @($p.Facts)) { & $a ('<tr><td>{0}</td><td>{1}</td><td>{2}</td><td>{3}</td></tr>' -f (& $e $f.Name), (& $e (Get-MspkiMigrationFactText -Fact $f)), (& $e (& $wd Evidence $f.State)), (& $e $(if ($f.State -eq 'Inaccessible') { 'Needs ' + $f.Right } elseif ($f.Reason) { $f.Reason } else { $f.Source }))) }
        & $a '</table><h3>Addresses</h3>'
        if (-not @($p.Addresses).Count) { & $a ('<p>{0}</p><table>' -f (& $e (Get-MspkiMigrationEmptyText -Part 'Addresses'))) } else { & $a '<table><tr><th>Kind</th><th>Address</th><th>How it depends on this server</th><th>Live until</th></tr>' }
        foreach ($x in @($p.Addresses)) { & $a ('<tr><td>{0}</td><td>{1}</td><td>{2}: {3}</td><td>{4}</td></tr>' -f (& $e $x.Kind), (& $e $x.Url), (& $e (& $wd Address $x.Class)), (& $e $x.ClassDetail), (& $e $(if ($x.LatestExpiry) { $x.LatestExpiry.Substring(0, 10) + ' (' + (& $wd Until $x.LatestExpiryState) + ')' } else { 'not known' }))) }
        & $a ('</table><h3>Runbook</h3><p class="muted">{0}</p>' -f (& $e $p.Runbook.Note))
        foreach ($ph in @($p.Runbook.Phases)) {
            & $a ('<h4>{0}: {1}</h4>' -f (& $e $ph.Title), (& $e $ph.What))
            if (-not @($ph.Steps).Count) { & $a ('<p>{0}</p>' -f (& $e (Get-MspkiMigrationEmptyText -Part 'Phase'))) }
            foreach ($num in @($ph.Steps)) {
                $s = @($p.Runbook.Steps | Where-Object { $_.Number -eq $num })[0]
                & $a ('<div class="step"><p class="v">{0}. {1} <span class="muted">({2})</span></p><p>Machine: {3}<br>Account: {4} ({5})' -f $s.Number, (& $e $s.What), (& $e $s.Id), (& $e $s.MachineText), (& $e $s.Account), (& $e $s.Context))
                foreach ($r in @($s.Rights)) { & $a ('<br>Right needed: {0} on {1}. Least privilege: {2} Source: {3}{4}' -f (& $e $r.Right), (& $e $r.Where), (& $e $r.LeastPrivilege), (& $e $r.Source), $(if ($r.Verified -ne 'yes') { ' (verify)' } else { '' })) }
                & $a ('<br>Why: {0}</p>' -f (& $e $s.Why))
                if ($s.Command) { & $a ('<pre>{0}</pre>' -f (& $e $s.Command)) } else { & $a ('<p>By hand (this step has no command): {0}</p>' -f (& $e $(if ($s.ByHand) { $s.ByHand } else { 'as described above.' }))) }
                & $a ('<p>Expected: {0}<br>How to check: {1}{2}</p></div>' -f (& $e $s.Expected), (& $e $s.Check), $(if ($s.RollbackPoint) { '<br>Rollback point: ' + (& $e $s.RollbackPoint) } else { '' }))
            }
        }
        & $a '<h3>Migration view: step sequence</h3><table><tr><th>Step</th><th>Phase</th><th>What</th><th>Machine</th><th>What it touches</th></tr>'
        $label = @{}; foreach ($nd in @($p.View.Nodes)) { $label[[string]$nd.Id] = [string]$nd.Label }
        foreach ($q in @($p.View.Sequence)) { & $a ('<tr><td>{0}</td><td>{1}</td><td>{2}</td><td>{3}</td><td>{4}</td></tr>' -f $q.Number, (& $e (& $wd Phase $q.Phase)), (& $e $q.What), (& $e $q.Machine), (& $e ((@($q.Nodes | ForEach-Object { $label[[string]$_] })) -join ', '))) }
        & $a '</table>'
    }
    & $a '<h2>Learning cards</h2>'
    foreach ($c in @($Plan.Cards)) { & $a ('<p><b>{0}.</b> {1}</p>' -f (& $e $c.Title), (& $e $c.Text)) }
    & $a '</body></html>'
    return $sb.ToString()
}

function ConvertTo-MspkiMigrationCompareMarkdown {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Comparison)
    $m = { param($t) ConvertTo-MspkiMigrationMdText ([string]$t) }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine(('# Before and after: {0}' -f (& $m $Comparison.CA)))
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine(('Before: {0} on {1}. After: {2} on {3}. {4}.' -f (& $m $Comparison.Before.StartedAt), (& $m $Comparison.Before.Host), (& $m $Comparison.After.StartedAt), (& $m $Comparison.After.Host), $Comparison.Summary.Text))
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('| Area | Check | Before | After | Result | Detail |'); [void]$sb.AppendLine('|---|---|---|---|---|---|')
    foreach ($i in @($Comparison.Items)) { [void]$sb.AppendLine(('| {0} | {1} | {2} | {3} | {4} | {5} |' -f $i.Area, (& $m $i.Check), (& $m $i.Before), (& $m $i.After), (Get-MspkiMigrationWord -Kind Comparison -Value $i.Result), (& $m $i.Detail))) }
    return $sb.ToString()
}

function Write-MspkiMigrationExport {
    <#
    .SYNOPSIS
    Writes migration-plan.json, migration-plan.md and migration-plan.html (and, with -Comparison, migration-compare.json and .md) into the
    run output folder. Returns the paths written.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Folder, $Plan = $null, $Comparison = $null)
    $out = New-Object System.Collections.ArrayList
    if ($null -ne $Plan) {
        $p = Join-Path $Folder 'migration-plan.json'; Write-MspkiOutputFile -Path $p -Content (ConvertTo-Json -InputObject $Plan -Depth 14); [void]$out.Add($p)
        $p = Join-Path $Folder 'migration-plan.md'; Write-MspkiOutputFile -Path $p -Content (ConvertTo-MspkiMigrationMarkdown -Plan $Plan); [void]$out.Add($p)
        $p = Join-Path $Folder 'migration-plan.html'; Write-MspkiOutputFile -Path $p -Content (ConvertTo-MspkiMigrationHtml -Plan $Plan); [void]$out.Add($p)
    }
    if ($null -ne $Comparison) {
        $p = Join-Path $Folder 'migration-compare.json'; Write-MspkiOutputFile -Path $p -Content (ConvertTo-Json -InputObject $Comparison -Depth 8); [void]$out.Add($p)
        $p = Join-Path $Folder 'migration-compare.md'; Write-MspkiOutputFile -Path $p -Content (ConvertTo-MspkiMigrationCompareMarkdown -Comparison $Comparison); [void]$out.Add($p)
    }
    return @($out)
}
