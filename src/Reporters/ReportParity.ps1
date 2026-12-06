# report.html sections added for the old toolkit's views (FIX-5 C1; docs/PARITY.md): the addresses of the run (PW-3, PW-4), this
# computer's certificates (PW-6) and which right unlocks which check (PW-8). Same style as the other sections (cards, tables, muted notes).

function New-MspkiHtmlEndpoints {
    <#
    .SYNOPSIS
    Section "Addresses the run found": every AIA, CDP, OCSP, CES, CEP and NDES address, where it was found, whether this run contacted it
    and each layer's result (Inventory.EndpointTable; rebuilt from Inventory.Leads for an older result). The same rows are in endpoints.csv.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [AllowEmptyCollection()][object[]]$Findings = @())
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $t = $null
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['EndpointTable']) { $t = $Inventory.EndpointTable }
    if ($null -eq $t) { $t = Get-MspkiEndpointTable -Inventory $Inventory -Findings $Findings }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('<section id="endpoints"><h2>Addresses the run found</h2>')
    if (@($t.Rows).Count -eq 0) { [void]$sb.Append('<div class="card muted">No address was found in this result (no CA, certificate or policy named one, or the result was written by an older version).</div></section>'); return $sb.ToString() }
    [void]$sb.AppendFormat('<p class="muted">Every address that CA settings, certificates, CRLs, Active Directory or this computer''s policy named, where it was found, and what each part of the check said. {0} addresses; {1} contacted by this run, {2} not contacted (the run does not contact an address that only an untrusted source names, or any address with -SkipNetwork); {3} failing. The same rows are in endpoints.csv.</p>', $t.Counts.Addresses, $t.Counts.Contacted, $t.Counts.NotContacted, $t.Counts.Failing)
    [void]$sb.Append('<div class="card" style="overflow-x:auto"><table><thead><tr><th>Kind</th><th>Address</th><th>Found in</th><th>Contacted</th><th>DNS</th><th>TCP</th><th>TLS</th><th>HTTP or LDAP</th><th>Content</th><th>Result</th><th>Findings</th></tr></thead><tbody>')
    foreach ($r in @($t.Rows)) {
        $links = @(@($r.FindingIds) | Select-Object -First 6 | ForEach-Object { '<a href="#{0}">{0}</a>' -f (& $e $_) }) -join ' '
        [void]$sb.AppendFormat('<tr><td>{0}</td><td class="mono">{1}<div class="small muted">{2}</div></td><td class="small">{3}</td><td>{4}</td><td>{5}</td><td>{6}</td><td>{7}</td><td>{8}</td><td>{9}</td><td><b>{10}</b></td><td>{11}</td></tr>',
            (& $e $r.KindText), (& $e $r.Url), (& $e $r.RelatedCAs), (& $e $r.FoundIn), $(if ($r.Contacted) { 'Yes' } else { 'No' }), (& $e $r.Dns), (& $e $r.Tcp), (& $e $r.Tls), (& $e $r.Http), (& $e $r.Content), (& $e $r.Result), $links)
    }
    [void]$sb.Append('</tbody></table></div></section>')
    return $sb.ToString()
}

function New-MspkiHtmlLocalCertificates {
    <#
    .SYNOPSIS
    Section "This computer's certificates": the certificates in this computer's and this user's personal stores that chain to a discovered
    CA or come from a template of the forest (Inventory.LocalCertificates), soonest expiry first. Public facts only.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory)
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('<section id="local-certificates"><h2>This computer''s certificates</h2>')
    $l = $null
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['LocalCertificates']) { $l = $Inventory.LocalCertificates }
    if ($null -eq $l) { [void]$sb.Append('<div class="card muted">Not in this result: it was written by an older version, or the run stopped before the local evidence was read.</div></section>'); return $sb.ToString() }
    if (@($l.Rows).Count -eq 0) { [void]$sb.Append('<div class="card muted">No certificate in this computer''s or this user''s personal store chains to a CA this run found or comes from a template of the forest.</div></section>'); return $sb.ToString() }
    [void]$sb.AppendFormat('<p class="muted">Certificates in the personal stores of this computer and of the account that ran the check that chain to a CA this run found, or come from a template of the forest: {0} in all, {1} from a discovered CA, {2} expired, {3} expiring within 30 days. No private key is read. The same rows are in local-certificates.csv.</p>', $l.Counts.Certificates, $l.Counts.FromDiscoveredCa, $l.Counts.Expired, $l.Counts.Expiring30)
    [void]$sb.Append('<div class="card" style="overflow-x:auto"><table><thead><tr><th>Subject</th><th>Issued by</th><th>Template</th><th>Valid to</th><th class="n">Days left</th><th>Store</th><th>How it got here</th></tr></thead><tbody>')
    foreach ($r in @($l.Rows)) {
        $days = $(if ($r.Expired) { 'expired' } elseif ($null -ne $r.DaysLeft) { [string]$r.DaysLeft } else { '' })
        [void]$sb.AppendFormat('<tr><td>{0}<div class="small muted mono">{1}</div></td><td>{2}</td><td>{3}</td><td>{4}</td><td class="n">{5}</td><td class="small">{6}</td><td class="small">{7}</td></tr>',
            (& $e $r.Subject), (& $e $r.Thumbprint), (& $e $(if ($r.IssuedBy) { $r.IssuedBy } else { $r.Issuer })), (& $e $r.Template), (& $e $r.NotAfter), (& $e $days), (& $e $r.Stores), (& $e $r.Origin))
    }
    [void]$sb.Append('</tbody></table></div></section>')
    return $sb.ToString()
}

function Get-MspkiRightsTable {
    <#
    .SYNOPSIS
    PW-8: one row per check of the coverage model with the right it needs, who has it by default, whether a normal domain user is expected to
    complete it (src/Knowledge/Rights.psd1), and what happened in this run (the coverage state, in words).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), $RunInfo = $null, $Inventory = $null)
    $data = Import-PowerShellDataFile -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'Knowledge\Rights.psd1')
    $cov = $null
    try { $cov = Get-MspkiRunCoverage -Findings @($Findings) -RunInfo $RunInfo -Inventory $Inventory } catch { $cov = $null }
    $state = @{}; $what = @{}
    if ($null -ne $cov) { foreach ($a in @($cov.Areas)) { foreach ($c in @($a.Checks)) { $state[[string]$c.Id] = [string]$c.State; $what[[string]$c.Id] = [string]$c.What } } }
    $words = @{ Ran = 'made'; Partial = 'partly made'; Refused = 'refused to this account'; Failed = 'tried, did not work'; NotAttempted = 'not tried'; NotApplicable = 'nothing to check'; Beyond = 'not made from here' }
    $issued = $null
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['IssuedCertificates'] -and $null -ne $Inventory.IssuedCertificates) { $issued = $Inventory.IssuedCertificates }
    return @(foreach ($r in @($data.Checks)) {
            $id = [string]$r.Id
            $st = $(if ($state.ContainsKey($id)) { $state[$id] } else { '' })
            $run = $(if ($st -and $words.ContainsKey($st)) { $words[$st] } elseif ($id -eq 'issued') { $(if ($null -eq $issued) { 'not asked for (opt-in)' } else { ((@($issued.CAs | ForEach-Object { [string]$_.Status }) | Select-Object -Unique) -join ', ').ToLowerInvariant() }) } else { 'not in this result' })
            [pscustomobject][ordered]@{ Id = $id; What = $(if ($what.ContainsKey($id)) { $what[$id] } elseif ($id -eq 'issued') { 'Issued-certificate inventory' } else { $id }); Right = [string]$r.Right; WhoByDefault = [string]$r.WhoByDefault; NormalUser = [string]$r.NormalUser; ThisRun = $run }
        })
}

function New-MspkiHtmlRights {
    <#
    .SYNOPSIS
    Section "Which right unlocks which check" (PW-8): the checks, the right each needs, who has it by default, whether a normal domain user
    is expected to complete it, and what happened in this run.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), $RunInfo = $null, $Inventory = $null)
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $rows = @(Get-MspkiRightsTable -Findings $Findings -RunInfo $RunInfo -Inventory $Inventory)
    $who = ''; if ($null -ne $RunInfo) { $who = '{0}{1}' -f [string]$RunInfo.UserContext, $(if ($RunInfo.IsAdmin) { ' (administrator)' } else { ' (not an administrator)' }) }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('<section id="rights"><h2>Which right unlocks which check</h2>')
    [void]$sb.AppendFormat('<p class="muted">Most checks need only what every domain user has. The ones marked "No" need rights a normal user does not have; they are reported as "needs rights" and never decide the exit code. This run: {0}.</p>', (& $e $who))
    [void]$sb.Append('<div class="card" style="overflow-x:auto"><table><thead><tr><th>Check</th><th>What it needs</th><th>Who has it by default</th><th>A normal user</th><th>In this run</th></tr></thead><tbody>')
    foreach ($r in $rows) {
        [void]$sb.AppendFormat('<tr><td>{0}</td><td class="small">{1}</td><td class="small">{2}</td><td>{3}</td><td>{4}</td></tr>', (& $e $r.What), (& $e $r.Right), (& $e $r.WhoByDefault), (& $e $r.NormalUser), (& $e $r.ThisRun))
    }
    [void]$sb.Append('</tbody></table></div></section>')
    return $sb.ToString()
}

function New-MspkiHtmlDecommission {
    <#
    .SYNOPSIS
    BUILD-3 F3: section "Decommission readiness": per CA the verdict, the reasons, every item (what blocks retirement and what is clean-up),
    the advice per kind (src/Knowledge/Decommission.psd1) and what could not be checked (Inventory.DecommissionReadiness).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory)
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('<section id="decommission"><h2>Decommission readiness</h2>')
    $d = $null
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['DecommissionReadiness']) { $d = $Inventory.DecommissionReadiness }
    if ($null -eq $d) { [void]$sb.Append('<div class="card muted">Not in this result: it was written by an older version, or the run stopped before it was built.</div></section>'); return $sb.ToString() }
    $kb = Get-MspkiDecommissionKnowledge
    [void]$sb.AppendFormat('<p class="muted">What still depends on each CA before it can be retired ({0}), from what this run read. Read-only: nothing is changed. Items marked "blocks retirement" break when the CA goes; the others are clean-up. The same rows are in decommission-readiness.csv.</p>', (& $e $d.Requested))
    if (@($d.CAs).Count -eq 0) { [void]$sb.Append('<div class="card muted">No CA of this run matches the names asked for.</div></section>'); return $sb.ToString() }
    $badge = @{ NotReady = 'Fail'; NotKnown = 'Warning'; ReadyExcept = 'Warning'; NothingFound = 'Pass' }
    foreach ($c in @($d.CAs)) {
        [void]$sb.AppendFormat('<div class="card"><h3>{0} <span class="badge st-{1}">{2}</span></h3><p class="small muted">{3}{4}</p>', (& $e $c.CA), $badge[[string]$c.Verdict], (& $e $c.VerdictText), (& $e $c.Meaning), $(if ($c.Host) { ' Host: ' + (& $e $c.Host) + '.' } else { '' }))
        if (@($c.Items).Count -gt 0) {
            [void]$sb.Append('<div style="overflow-x:auto"><table><thead><tr><th>Kind</th><th>Item</th><th>Detail</th><th>Blocks retirement</th></tr></thead><tbody>')
            foreach ($i in @($c.Items)) { [void]$sb.AppendFormat('<tr><td>{0}</td><td>{1}</td><td class="small">{2}</td><td>{3}</td></tr>', (& $e $kb.Kinds[$i.Kind].Title), (& $e $i.Name), (& $e $i.Detail), $(if ($i.Blocking) { 'yes' } else { 'no' })) }
            [void]$sb.Append('</tbody></table></div>')
            [void]$sb.Append('<p class="small"><b>What to do</b></p><ul class="small">')
            foreach ($k in @($c.Items | ForEach-Object { $_.Kind } | Select-Object -Unique)) { [void]$sb.AppendFormat('<li><b>{0}:</b> {1}</li>', (& $e $kb.Kinds[$k].Title), (& $e $kb.Kinds[$k].Advice)) }
            [void]$sb.Append('</ul>')
        }
        else { [void]$sb.Append('<p class="small">Nothing found that depends on this CA.</p>') }
        if (@($c.NotChecked).Count -gt 0) {
            [void]$sb.AppendFormat('<p class="small"><b>{0}</b></p><ul class="small muted">', (& $e $kb.Kinds['NotChecked'].Title))
            foreach ($x in @($c.NotChecked)) { [void]$sb.AppendFormat('<li>{0}</li>', (& $e $x)) }
            [void]$sb.Append('</ul>')
        }
        [void]$sb.Append('</div>')
    }
    [void]$sb.Append('<p class="small muted">The staged plan for retiring a hierarchy (replacement services, re-issue, stop issuing, final CRL, remove the roles, clean the directory, export the machines) is in the product documentation.</p></section>')
    return $sb.ToString()
}
