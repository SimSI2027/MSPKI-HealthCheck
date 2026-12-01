# The endpoint list of a run (FIX-5 C1, parity work packages PW-3 and PW-4; docs/PARITY.md rows 4 and 5): every address the run found
# (AIA, CDP, Freshest CRL, OCSP, CES, CEP, NDES), where it was found, whether this run contacted it, and what each layer of the check
# said. Pure: built from Inventory.Leads (the lead registry as results.json keeps it) and the findings; works for older results too.

$script:MspkiEndpointKindText = [ordered]@{
    AIA = 'CA certificate (AIA)'; CDP = 'CRL (CDP)'; FreshestCRL = 'Delta CRL (Freshest CRL)'; OCSP = 'OCSP responder'
    CES = 'Enrollment web service (CES)'; CEP = 'Enrollment policy web service (CEP)'; NDES = 'NDES / SCEP'
}
$script:MspkiEndpointLayers = [ordered]@{ Dns = 'DnsStatus'; Tcp = 'TcpStatus'; Tls = 'TlsStatus'; Http = 'HttpStatus'; Content = 'ContentStatus' }
$script:MspkiEndpointStatusRank = @{ Critical = 6; Fail = 5; Error = 4; Warning = 3; Skipped = 2; Information = 1; Pass = 1; NotApplicable = 0 }

function Get-MspkiEndpointTable {
    <#
    .SYNOPSIS
    One row per address of the run (each URL variant of each lead): kind, address, host, where it was found, the CAs it belongs to,
    whether it was contacted, the result of each layer (DNS, TCP, TLS, HTTP, content) and the worst result, with the finding ids.
    .OUTPUTS
    { Rows[] { Kind; KindText; Url; Host; Scope; FoundIn; RelatedCAs; Contacted; Dns; Tcp; Tls; Http; Content; Result; StatusCode;
      FindingIds[] }; Counts { Addresses; Contacted; NotContacted; Failing; ByKind{} } }
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [AllowEmptyCollection()][object[]]$Findings = @())
    $leads = @()
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['Leads']) { $leads = @($Inventory.Leads | Where-Object { $null -ne $_ }) }
    $norm = { param([string]$u) $u.Trim().TrimEnd('/').ToLowerInvariant() }
    $byUrl = @{}
    foreach ($f in @($Findings | Where-Object { $null -ne $_ -and $_.Endpoint -and [string]$_.Category -ne 'StaleRef' })) {
        $k = & $norm ([string]$f.Endpoint)
        if (-not $byUrl.ContainsKey($k)) { $byUrl[$k] = New-Object System.Collections.ArrayList }
        [void]$byUrl[$k].Add($f)
    }
    $rows = New-Object System.Collections.ArrayList
    $seen = @{}
    foreach ($l in ($leads | Sort-Object { [string]$_.Kind }, { [string]$_.Url })) {
        $variants = @($l.Variants | Where-Object { $_ }); if ($variants.Count -eq 0) { $variants = @([string]$l.Url) }
        foreach ($u in $variants) {
            $k = & $norm ([string]$u)
            if ($seen.ContainsKey($k)) { continue }
            $seen[$k] = $true
            $fs = @(); if ($byUrl.ContainsKey($k)) { $fs = @($byUrl[$k]) }
            $layer = [ordered]@{}
            foreach ($n in $script:MspkiEndpointLayers.Keys) {
                $p = $script:MspkiEndpointLayers[$n]
                $vals = @($fs | ForEach-Object { if ($null -ne $_.PSObject.Properties[$p]) { [string]$_.$p } } | Where-Object { $_ -and $_ -notin @('NotTested', 'NotApplicable') })
                $layer[$n] = $(if ($vals -contains 'Fail' -or $vals -contains 'Error' -or $vals -contains 'Timeout') { 'Fail' } elseif ($vals -contains 'PermissionDenied') { 'Refused' } elseif ($vals -contains 'Warning') { 'Warning' } elseif ($vals -contains 'Pass') { 'Pass' } else { '' })
            }
            $contacted = @($layer.Values | Where-Object { $_ }).Count -gt 0
            $worst = $null; $wr = -1
            foreach ($f in $fs) { $r = [int]$script:MspkiEndpointStatusRank[[string]$f.Status]; if ($r -gt $wr) { $wr = $r; $worst = $f } }
            $kind = [string]$l.Kind
            [void]$rows.Add([pscustomobject][ordered]@{
                    Kind       = $kind
                    KindText   = $(if ($script:MspkiEndpointKindText.Contains($kind)) { $script:MspkiEndpointKindText[$kind] } else { $kind })
                    Url        = [string]$u
                    Host       = [string]$l.Host
                    Scope      = [string]$l.Scope
                    FoundIn    = ((@($l.Origins | Where-Object { $_ } | Select-Object -First 3)) -join '; ')
                    RelatedCAs = ((@($l.RelatedCAs | Where-Object { $_ })) -join ', ')
                    Contacted  = $contacted
                    Dns        = $layer.Dns; Tcp = $layer.Tcp; Tls = $layer.Tls; Http = $layer.Http; Content = $layer.Content
                    Result     = $(if ($null -ne $worst) { [string]$worst.Status } elseif ($contacted) { 'Pass' } else { 'Not checked' })
                    StatusCode = $(if ($null -ne $worst) { [string]$worst.StatusCode } else { '' })
                    FindingIds = [string[]]@($fs | ForEach-Object { [string]$_.Id })
                })
        }
    }
    $byKind = [ordered]@{}
    foreach ($g in @($rows | Group-Object Kind | Sort-Object Name)) { $byKind[$g.Name] = $g.Count }
    return [pscustomobject][ordered]@{
        Rows   = @($rows)
        Counts = [pscustomobject][ordered]@{
            Addresses    = $rows.Count
            Contacted    = @($rows | Where-Object { $_.Contacted }).Count
            NotContacted = @($rows | Where-Object { -not $_.Contacted }).Count
            Failing      = @($rows | Where-Object { $_.Result -in @('Fail', 'Critical', 'Error') }).Count
            ByKind       = [pscustomobject]$byKind
        }
    }
}

function ConvertTo-MspkiEndpointCsv {
    <#
    .SYNOPSIS
    endpoints.csv (FIX-5 C1, PW-4): one line per address with the layer results. Plain words, no internal ids except the finding ids.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Table)
    $q = { param($v) '"' + ([string]$v).Replace('"', '""') + '"' }
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add((@('Kind', 'Address', 'Host', 'Scope', 'Found in', 'CAs', 'Contacted by this run', 'DNS', 'TCP', 'TLS', 'HTTP or LDAP', 'Content', 'Result', 'Status code', 'Findings') | ForEach-Object { & $q $_ }) -join ',')
    foreach ($r in @($Table.Rows)) {
        $lines.Add((@($r.KindText, $r.Url, $r.Host, $r.Scope, $r.FoundIn, $r.RelatedCAs, $(if ($r.Contacted) { 'Yes' } else { 'No' }), $r.Dns, $r.Tcp, $r.Tls, $r.Http, $r.Content, $r.Result, $r.StatusCode, (@($r.FindingIds) -join ' ')) | ForEach-Object { & $q $_ }) -join ',')
    }
    return ($lines -join "`r`n") + "`r`n"
}
