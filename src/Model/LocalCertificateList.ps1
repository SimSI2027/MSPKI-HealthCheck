# "This computer" (FIX-5 C1, parity work package PW-6; docs/PARITY.md row 8): the certificates in this computer's and this user's
# personal stores that chain to a discovered CA or come from a template of the forest, with template, validity, store and how they got
# there. Pure: built from the entity graph export (LocalCertificate entities and their issuedBy / certificateOf relations). Public facts
# only: no private key is touched or reported (the local evidence stage never opens one).

function Get-MspkiLocalCertificateList {
    <#
    .SYNOPSIS
    Rows for this computer's certificates from the graph export: Subject, IssuedBy (the CA by name when the chain reaches a discovered CA),
    Template, NotBefore, NotAfter, DaysLeft, Expired, Stores, Origin, DnsNames. Sorted by days left (soonest first).
    .OUTPUTS
    { Rows[]; Counts { Certificates; Expired; Expiring30; FromDiscoveredCa } }
    #>
    [CmdletBinding()]
    param([AllowNull()]$Graph, [DateTime]$Now = (Get-MspkiUtcNow))
    $rows = New-Object System.Collections.ArrayList
    $out = { [pscustomobject][ordered]@{ Rows = @($rows | Sort-Object @{ Expression = { if ($null -eq $_.DaysLeft) { [int]::MaxValue } else { [int]$_.DaysLeft } } }, Subject)
            Counts = [pscustomobject][ordered]@{ Certificates = $rows.Count; Expired = @($rows | Where-Object { $_.Expired }).Count
                Expiring30 = @($rows | Where-Object { -not $_.Expired -and $null -ne $_.DaysLeft -and $_.DaysLeft -le 30 }).Count
                FromDiscoveredCa = @($rows | Where-Object { $_.IssuedBy }).Count } } }
    if ($null -eq $Graph -or $null -eq $Graph.PSObject.Properties['Entities']) { return (& $out) }
    $ent = @{}; foreach ($e in @($Graph.Entities | Where-Object { $null -ne $_ })) { $ent[[string]$e.Id] = $e }
    $rel = @($Graph.Relations | Where-Object { $null -ne $_ })
    $issuer = @{}; foreach ($r in @($rel | Where-Object { [string]$_.Type -eq 'issuedBy' })) { if (-not $issuer.ContainsKey([string]$r.From)) { $issuer[[string]$r.From] = [string]$r.To } }
    $caOf = @{}; foreach ($r in @($rel | Where-Object { [string]$_.Type -eq 'certificateOf' })) { $caOf[[string]$r.From] = [string]$r.To }
    $prop = { param($e, [string]$n) $p = $e.Properties; if ($null -eq $p) { return $null }; if ($p -is [hashtable]) { return $p[$n] }; if ($null -ne $p.PSObject.Properties[$n]) { return $p.$n }; return $null }
    foreach ($e in @($Graph.Entities | Where-Object { $null -ne $_ -and [string]$_.Type -eq 'LocalCertificate' })) {
        $id = [string]$e.Id
        # The CA: issuedBy leads to a CA certificate, certificateOf from there to the CA (its name); else the CA certificate's own name.
        $by = ''
        if ($issuer.ContainsKey($id)) {
            $cc = $issuer[$id]
            if ($caOf.ContainsKey($cc) -and $ent.ContainsKey($caOf[$cc])) { $by = [string]$ent[$caOf[$cc]].Name }
            elseif ($ent.ContainsKey($cc)) { $by = [string]$ent[$cc].Name }
        }
        $na = $null; try { $v = & $prop $e 'NotAfter'; if ($v) { $na = ([DateTime]$v).ToUniversalTime() } } catch { $na = $null }
        $nb = $null; try { $v = & $prop $e 'NotBefore'; if ($v) { $nb = ([DateTime]$v).ToUniversalTime() } } catch { $nb = $null }
        $days = $(if ($null -ne $na) { [int][math]::Floor(($na - $Now.ToUniversalTime()).TotalDays) } else { $null })
        [void]$rows.Add([pscustomobject][ordered]@{
                Subject   = [string](& $prop $e 'Subject')
                IssuedBy  = $by
                Issuer    = [string](& $prop $e 'Issuer')
                Template  = [string](& $prop $e 'Template')
                NotBefore = $(if ($null -ne $nb) { $nb.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '' })
                NotAfter  = $(if ($null -ne $na) { $na.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '' })
                DaysLeft  = $days
                Expired   = ($null -ne $na -and $na -lt $Now.ToUniversalTime())
                Stores    = ((@(& $prop $e 'Stores') | Where-Object { $_ }) -join ', ')
                Origin    = [string](& $prop $e 'Origin')
                DnsNames  = ((@(& $prop $e 'DnsNames') | Where-Object { $_ }) -join ', ')
                Thumbprint = ([string]$id -replace '^localcert:', '').ToUpperInvariant()
            })
    }
    return (& $out)
}

function ConvertTo-MspkiLocalCertificateCsv {
    # local-certificates.csv (FIX-5 C1, PW-6): one line per certificate; public facts only.
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$List)
    $q = { param($v) '"' + ([string]$v).Replace('"', '""') + '"' }
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add((@('Subject', 'Issued by (CA)', 'Issuer', 'Template', 'Valid from', 'Valid to', 'Days left', 'Expired', 'Stores', 'How it got here', 'DNS names', 'Thumbprint') | ForEach-Object { & $q $_ }) -join ',')
    foreach ($r in @($List.Rows)) {
        $lines.Add((@($r.Subject, $r.IssuedBy, $r.Issuer, $r.Template, $r.NotBefore, $r.NotAfter, $r.DaysLeft, $(if ($r.Expired) { 'Yes' } else { 'No' }), $r.Stores, $r.Origin, $r.DnsNames, $r.Thumbprint) | ForEach-Object { & $q $_ }) -join ',')
    }
    return ($lines -join "`r`n") + "`r`n"
}
