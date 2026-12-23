# PQC-1: the Quantum Readiness section of report.html, its executive line, and QuantumInventory.csv / .json (docs/PQC-DESIGN.md
# sections 8 to 10). Everything is built from Inventory.QuantumReadiness, so a results file opened from disk shows the same section,
# read-only. Quantum Readiness has no fix scripts (D53), so there is nothing to hide in a loaded report.

$script:MspkiQuantumCsvColumns = @('Touchpoint', 'Hierarchy', 'Item', 'Role', 'Subject', 'Issuer', 'KeyFamily', 'KeyParameter', 'KeyClass', 'SignatureFamily',
    'SignatureHash', 'SignatureAlgorithm', 'SignatureClass', 'Class', 'ValidFrom', 'ValidTo', 'After2030', 'After2035', 'SourceAddress', 'SizeBytes',
    'KeyOid', 'SignatureOid', 'Thumbprint', 'RelatedCA')

function Get-MspkiQuantumModel {
    # Inventory.QuantumReadiness, or $null when the result has none (an older version, or the stage did not run). Pure.
    [CmdletBinding()]
    param([AllowNull()]$Inventory)
    if ($null -eq $Inventory -or $null -eq $Inventory.PSObject.Properties['QuantumReadiness']) { return $null }
    return $Inventory.QuantumReadiness
}

function ConvertTo-MspkiQuantumInventoryCsv {
    <#
    .SYNOPSIS
    QuantumInventory.csv: one row per cryptographic item (design section 10). Formula starters are neutralised like findings.csv.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append((($script:MspkiQuantumCsvColumns | ForEach-Object { ConvertTo-MspkiCsvField $_ }) -join ',')).Append("`r`n")
    foreach ($r in @($Model.Inventory.Rows)) {
        if ($null -eq $r) { continue }
        $cells = foreach ($c in $script:MspkiQuantumCsvColumns) { ConvertTo-MspkiCsvField $r.$c }
        [void]$sb.Append(($cells -join ',')).Append("`r`n")
    }
    return $sb.ToString()
}

function ConvertTo-MspkiQuantumInventoryJson {
    <#
    .SYNOPSIS
    QuantumInventory.json: the stage, the hierarchy facts, the coverage and every inventory row, for other tools.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model, $RunInfo = $null)
    $doc = [ordered]@{
        Schema = 'MspkiHealthCheck.QuantumInventory'; SchemaVersion = [int]$Model.SchemaVersion; Knowledge = [string]$Model.Knowledge
        ToolVersion = $(if ($null -ne $RunInfo) { [string]$RunInfo.ToolVersion } else { '' })
        RunStartedUtc = $(if ($null -ne $RunInfo) { [string]$RunInfo.StartedUtc } else { '' })
        Note = 'Planning information. Quantum Readiness never changes the PKI score or the exit code.'
        Stage = $Model.Stage; Counts = $Model.Counts; Hierarchies = @($Model.Hierarchies | ForEach-Object { [ordered]@{ Root = $_.Root; Fact = $_.Fact; WeakestLink = $_.WeakestLink; Note = $_.Note
                    Chain = @($_.Chain | ForEach-Object { [ordered]@{ Name = $_.Name; Key = $_.KeyText; Signature = $_.SignatureText; Class = $_.Class; NotAfter = $_.NotAfter } }) } })
        Coverage = @($Model.Coverage); Items = @($Model.Inventory.Rows)
        # PQC-2 (PQ1-2): what each CA issued, counted per key algorithm family and level (only when the issued-certificate reader ran).
        IssuedAlgorithms = @($(if ($null -ne $Model.PSObject.Properties['IssuedAlgorithms']) { @($Model.IssuedAlgorithms) } else { @() }))
    }
    return (ConvertTo-Json -InputObject $doc -Depth 8)
}

function Get-MspkiQuantumExecutiveLine {
    # The one executive-summary line (design section 9), or '' when the result has no Quantum Readiness section. Pure.
    [CmdletBinding()]
    param([AllowNull()]$Inventory)
    $m = Get-MspkiQuantumModel -Inventory $Inventory
    if ($null -eq $m) { return '' }
    return [string]$m.ExecutiveLine
}

function New-MspkiHtmlQuantumReadiness {
    <#
    .SYNOPSIS
    The "Quantum Readiness" section of report.html: stage and next step, the 2030 and 2035 timeline, one fact per hierarchy, the planning
    cards (PQ-01 to PQ-12), CA platforms and templates, the inventory and what was read. Uses the report's existing styles only.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [AllowEmptyCollection()][object[]]$Findings = @())
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $m = Get-MspkiQuantumModel -Inventory $Inventory
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('<section id="quantum"><h2>Quantum Readiness</h2>')
    if ($null -eq $m) { [void]$sb.Append('<div class="card muted">Not in this result: it was written by an older version, or the run stopped before this section was built.</div></section>'); return $sb.ToString() }
    [void]$sb.Append('<p class="muted">Planning information about the cryptography of this PKI, measured against the NIST timeline (quantum-vulnerable algorithms deprecated after 2030, disallowed after 2035). It never changes the score or the exit code, and it has no fix scripts.</p>')

    # Stage
    $st = $m.Stage
    [void]$sb.AppendFormat('<div class="card"><b>{0}</b>', (& $e $st.Text))
    foreach ($n in @($(if ($null -ne $st.PSObject.Properties['Held']) { $st.Held }), $(if ($null -ne $st.PSObject.Properties['Already']) { $st.Already })) | ForEach-Object { $_ } | Where-Object { $_ }) { [void]$sb.AppendFormat('<div style="margin-top:6px">{0}</div>', (& $e $n)) }
    if ($st.NextStep) { [void]$sb.AppendFormat('<div style="margin-top:6px">{0}</div>', (& $e $st.NextStep)) }
    [void]$sb.Append('<ol class="small" style="margin:8px 0 0 18px;padding:0">')
    foreach ($s in @($m.Stages)) {
        [void]$sb.AppendFormat('<li{0}><b>{1}</b> &middot; {2}{3}<ul style="margin:2px 0 4px 14px;padding:0">', $(if ($s.Current) { ' aria-current="step"' } else { '' }), (& $e $s.Name), $(if ($s.Reached) { 'reached' } else { 'not reached' }), $(if ($null -ne $s.PSObject.Properties['Meaning'] -and $s.Meaning) { '. <span class="muted">' + (& $e $s.Meaning) + '</span>' } else { '' }))
        foreach ($c in @($s.Criteria)) {
            $mark = $(if ($c.Met -eq $true) { 'met' } elseif ($c.Met -eq $false) { 'not met' } else { 'could not check' })
            [void]$sb.AppendFormat('<li>{0}: <span class="{1}">{2}</span>{3}</li>', (& $e $c.Text), $(if ($c.Met -eq $true) { 's-pass' } elseif ($c.Met -eq $false) { 's-warn' } else { 'muted' }), $mark, $(if ($c.Evidence) { ' <span class="muted">(' + (& $e $c.Evidence) + ')</span>' } else { '' }))
        }
        [void]$sb.Append('</ul></li>')
    }
    [void]$sb.Append('</ol></div>')

    # Timeline (a table: one row per CA certificate, valid-to against 2030 and 2035)
    [void]$sb.Append('<h3>CA certificates against the NIST timeline</h3><div class="card" style="overflow-x:auto"><table><thead><tr><th>Hierarchy</th><th>CA certificate</th><th>Role</th><th>Key / signature</th><th>Class</th><th>Valid to</th><th>After 2030</th><th>After 2035</th></tr></thead><tbody>')
    foreach ($b in @($m.Timeline.Bars)) {
        $warn = ($b.Class -in @('QuantumVulnerable', 'WeakToday'))
        [void]$sb.AppendFormat('<tr><td>{0}</td><td>{1}</td><td>{2}</td><td class="small">{3} / {4}</td><td>{5}</td><td>{6}</td><td class="{7}">{8}</td><td class="{9}">{10}</td></tr>',
            (& $e $b.Hierarchy), (& $e $b.Name), (& $e $b.Role), (& $e $b.KeyText), (& $e $b.SignatureText), (& $e $b.ClassLabel), (& $e $b.ValidTo),
            $(if ($b.After2030 -and $warn) { 's-warn' } else { '' }), $(if ($b.After2030) { 'yes' } else { 'no' }), $(if ($b.After2035 -and $warn) { 's-warn' } else { '' }), $(if ($b.After2035) { 'yes' } else { 'no' }))
    }
    [void]$sb.Append('</tbody></table></div>')

    # Hierarchies
    [void]$sb.Append('<h3>Hierarchies</h3><div class="grid g2">')
    foreach ($h in @($m.Hierarchies)) {
        [void]$sb.AppendFormat('<div class="card"><b>{0}</b> &middot; {1}', (& $e $h.Root), (& $e $h.FactLabel))
        if ($h.WeakestLink) { [void]$sb.AppendFormat('<div class="small">Weakest link: {0}</div>', (& $e $h.WeakestLink)) }
        if ($h.Note) { [void]$sb.AppendFormat('<div class="small muted">{0}</div>', (& $e $h.Note)) }
        [void]$sb.Append('<ul class="small" style="margin:6px 0 0 16px;padding:0">')
        foreach ($c in @($h.Chain)) { [void]$sb.AppendFormat('<li>{0}: {1}</li>', (& $e $c.Name), (& $e $c.Text)) }
        if (@($h.CrlSignatures).Count -gt 0) { [void]$sb.AppendFormat('<li>CRLs ({0} read): {1}</li>', [int]$h.CrlCount, (& $e (@($h.CrlSignatures) -join ', '))) }
        [void]$sb.Append('</ul></div>')
    }
    [void]$sb.Append('</div>')

    # Planning cards
    [void]$sb.Append('<h3>What to plan</h3>')
    foreach ($c in @($m.Cards)) {
        [void]$sb.AppendFormat('<details class="card" style="margin-bottom:8px"><summary><b>{0}</b> {1} &middot; {2} <span class="muted small">(<a href="#{3}">{3}</a>)</span></summary>', (& $e $c.Id), (& $e $c.Title), (& $e $c.Target), (& $e $c.FindingId))
        [void]$sb.AppendFormat('<p><b>What was found.</b> {0}</p><p><b>Why it matters.</b> {1}</p><p><b>What to plan.</b> {2}</p>', (& $e $c.WhatWasFound), (& $e $c.WhyItMatters), (& $e $c.WhatToPlan))
        if (@($c.Items).Count -gt 0) { [void]$sb.Append('<ul class="small">'); foreach ($i in @($c.Items)) { [void]$sb.AppendFormat('<li>{0}</li>', (& $e $i)) }; [void]$sb.Append('</ul>') }
        if (@($c.Sources).Count -gt 0) { [void]$sb.Append('<div class="small muted">Sources: '); [void]$sb.Append((@($c.Sources | ForEach-Object { '{0} ({1}) {2}' -f (& $e $_.Title), (& $e $_.Publisher), (& $e $_.Url) }) -join ' &middot; ')); [void]$sb.Append('</div>') }
        [void]$sb.Append('</details>')
    }

    # Platforms
    if (@($m.Platforms).Count -gt 0) {
        [void]$sb.Append('<h3>CA platforms</h3><div class="card" style="overflow-x:auto"><table><thead><tr><th>CA</th><th>Host</th><th>Can issue ML-DSA</th><th>Why</th><th>Key provider</th></tr></thead><tbody>')
        foreach ($p in @($m.Platforms)) {
            [void]$sb.AppendFormat('<tr><td>{0}</td><td>{1}</td><td class="{2}">{3}</td><td class="small">{4}</td><td class="small">{5}</td></tr>', (& $e $p.CA), (& $e $p.Host),
                $(switch ($p.State) { 'Capable' { 's-pass' } 'NotCapable' { 's-warn' } default { 'muted' } }), $(switch ($p.State) { 'Capable' { 'yes' } 'NotCapable' { 'no' } default { 'could not check' } }), (& $e $p.Text), (& $e $p.ProviderText))
        }
        [void]$sb.Append('</tbody></table></div>')
    }
    # Templates that matter (post-quantum or able to be)
    $tp = @($m.Templates | Where-Object { $_.PostQuantum -or $_.Capable })
    [void]$sb.AppendFormat('<h3>Templates</h3><p class="muted">{0} of {1} template(s) can issue post-quantum certificates; the others are listed in the findings.</p>', $tp.Count, @($m.Templates).Count)
    if ($tp.Count -gt 0) {
        [void]$sb.Append('<div class="card" style="overflow-x:auto"><table><thead><tr><th>Template</th><th>Algorithm</th><th>Compatibility</th><th>Provider</th><th>Purpose</th><th>Published on</th></tr></thead><tbody>')
        foreach ($t in $tp) { [void]$sb.AppendFormat('<tr><td>{0}</td><td>{1}</td><td>{2}</td><td class="small">{3}</td><td>{4}</td><td>{5}</td></tr>', (& $e $t.Name), (& $e $(if ($t.Algorithm) { $t.Algorithm } else { 'not set (classical)' })), (& $e $t.Compatibility), (& $e $t.Provider), (& $e $t.Purpose), (& $e $(if (@($t.PublishedOn).Count -gt 0) { @($t.PublishedOn) -join ', ' } else { 'not published' }))) }
        [void]$sb.Append('</tbody></table></div>')
    }

    # Inventory
    $rows = @($m.Inventory.Rows)
    [void]$sb.AppendFormat('<h3>Cryptographic inventory</h3><p class="muted">{0} item(s); the same rows are in QuantumInventory.csv and QuantumInventory.json.</p>', $rows.Count)
    [void]$sb.Append('<details class="card"><summary>Show the inventory</summary><div style="overflow-x:auto"><table><thead><tr><th>Where</th><th>Hierarchy</th><th>Item</th><th>Subject</th><th>Key</th><th>Signature</th><th>Class</th><th>Valid to</th><th>Address</th></tr></thead><tbody>')
    foreach ($r in $rows) {
        [void]$sb.AppendFormat('<tr><td>{0}</td><td>{1}</td><td>{2}</td><td class="small">{3}</td><td class="small">{4}</td><td class="small">{5}</td><td>{6}</td><td class="small">{7}</td><td class="small mono">{8}</td></tr>',
            (& $e $r.Touchpoint), (& $e $r.Hierarchy), (& $e ('{0} {1}' -f $r.Item, $r.Role).Trim()), (& $e $r.Subject), (& $e $r.KeyParameter), (& $e $r.SignatureAlgorithm), (& $e $r.ClassLabel), (& $e $r.ValidTo), (& $e $r.SourceAddress))
    }
    [void]$sb.Append('</tbody></table></div></details>')

    # Coverage
    [void]$sb.Append('<h3>What was read</h3><div class="card" style="overflow-x:auto"><table><thead><tr><th>Touchpoint</th><th>State</th><th>Detail</th><th>Account needed</th></tr></thead><tbody>')
    $words = @{ Read = 'read'; NotRead = 'not read'; NotUsed = 'not used in this run'; NeedsRights = 'needs rights'; Partial = 'partly read'; NotBuilt = 'not built yet' }
    foreach ($c in @($m.Coverage)) { [void]$sb.AppendFormat('<tr><td>{0}</td><td>{1}</td><td class="small">{2}</td><td class="small">{3}</td></tr>', (& $e $c.Touchpoint), (& $e $(if ($words.ContainsKey([string]$c.State)) { $words[[string]$c.State] } else { $c.State })), (& $e $c.Detail), (& $e $c.Account)) }
    [void]$sb.Append('</tbody></table></div>')

    # Learning cards
    if (@($m.LearningCards).Count -gt 0) {
        [void]$sb.Append('<h3>Learn</h3><div class="grid g2">')
        foreach ($l in @($m.LearningCards)) {
            [void]$sb.AppendFormat('<div class="card"><b>{0}</b><p class="small">{1}</p>', (& $e $l.Title), (& $e $l.Text))
            if (@($l.Findings | Where-Object { $_ }).Count -gt 0) { [void]$sb.AppendFormat('<div class="small muted">Goes with {0}</div>', (& $e (@($l.Findings | Where-Object { $_ }) -join ', '))) }
            if (@($l.Sources).Count -gt 0) { [void]$sb.AppendFormat('<div class="small muted">{0}</div>', (@($l.Sources | ForEach-Object { '{0} ({1}) {2}' -f (& $e $_.Title), (& $e $_.Publisher), (& $e $_.Url) }) -join ' &middot; ')) }
            [void]$sb.Append('</div>')
        }
        [void]$sb.Append('</div>')
    }
    [void]$sb.Append('</section>')
    return $sb.ToString()
}
