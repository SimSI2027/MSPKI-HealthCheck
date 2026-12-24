# Issued-certificate inventory (REQUIREMENTS IC-01 to IC-05): what each Enterprise CA has issued, by template, requester and expiry.
# OPT-IN (-IncludeIssuedCertificates): a CA database can be very large. Read-only: the in-box COM object CertificateAuthority.View only
# reads the database; no request is submitted and nothing is changed. Plain COM automation, no command-line tool, no compiled code.
# Only text, number and date columns are read (request id, template, requester, common name, validity, serial number, disposition and,
# since PQC-2 (PQ1-2), the public-key algorithm identifier and key length): never a certificate, request or key blob. Paged by request id, capped (default 50,000 rows per CA), cancellable between pages, every page
# time-limited. The rows go only to issued-certificates.csv in the run folder; results.json carries the summaries.

$script:MspkiIssuedColumns = @('Request.RequestID', 'CertificateTemplate', 'Request.RequesterName', 'CommonName', 'NotBefore', 'NotAfter', 'SerialNumber', 'Request.Disposition', 'PublicKeyAlgorithm', 'PublicKeyLength')
$script:MspkiIssuedDisposition = @{ '20' = 'Issued'; '21' = 'Revoked' }

# One page of the view. Runs inside a separate runspace (Invoke-MspkiTimeLimitedScript), so it is self-contained. $View is only for tests
# (a fake); the product always passes $null and the reader creates the COM object itself.
$script:MspkiIssuedDbReader = {
    param([string]$Config, [int64]$AfterId, [int]$PageSize, $View = $null)
    $result = @{ Rows = (New-Object System.Collections.ArrayList); Fatal = $null; More = $false; LastId = $AfterId }
    $columns = @('Request.RequestID', 'CertificateTemplate', 'Request.RequesterName', 'CommonName', 'NotBefore', 'NotAfter', 'SerialNumber', 'Request.Disposition', 'PublicKeyAlgorithm', 'PublicKeyLength')
    try {
        $v = $View
        if ($null -eq $v) { $v = New-Object -ComObject CertificateAuthority.View }
        $v.OpenConnection($Config)
        $v.SetResultColumnCount($columns.Count)
        foreach ($c in $columns) { $v.SetResultColumn($v.GetColumnIndex($false, $c)) }
        # Restrictions are ANDed. The first one also sorts the view: request id above the previous page, ascending (CVR_SEEK_GT = 0x10,
        # CVR_SORT_ASCEND = 1). Then issued (20) and revoked (21) only: CVR_SEEK_GE = 0x8 and CVR_SEEK_LE = 0x4 on the disposition.
        $v.SetRestriction($v.GetColumnIndex($false, 'Request.RequestID'), 0x10, 1, [int]$AfterId)
        $v.SetRestriction($v.GetColumnIndex($false, 'Request.Disposition'), 0x8, 0, 20)
        $v.SetRestriction($v.GetColumnIndex($false, 'Request.Disposition'), 0x4, 0, 21)
        $rows = $v.OpenView()
        $n = 0
        while ($rows.Next() -ne -1) {
            if ($n -ge $PageSize) { $result.More = $true; break }
            $n++
            $rec = @{}
            $cols = $rows.EnumCertViewColumn()
            while ($cols.Next() -ne -1) {
                $name = [string]$cols.GetName()
                $val = $cols.GetValue(0)
                if ($val -is [datetime]) { if ($val.Kind -eq 'Unspecified') { $val = [datetime]::SpecifyKind($val, 'Utc') }; $val = $val.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }   # the CA view returns UTC without saying so
                $rec[$name.ToLowerInvariant()] = [string]$val
            }
            [void]$result.Rows.Add($rec)
            $id = 0L
            if ([int64]::TryParse([string]$rec['request.requestid'], [ref]$id)) { $result.LastId = $id }
        }
    }
    catch {
        $e = $_.Exception
        while ($null -ne $e.InnerException) { $e = $e.InnerException }
        $result.Fatal = @{ HResult = ('{0:X8}' -f $e.HResult); Message = ([string]$e.Message).Trim() }
    }
    return $result
}

function Invoke-MspkiIssuedCertificatePage {
    <#
    .SYNOPSIS
    Reads one page of issued certificates from a CA in a separate runspace with a time limit. Returns { Completed; TimedOut; Errors; Result }.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Config, [int64]$AfterId = 0, [int]$PageSize = 5000, [int]$TimeoutSeconds = 60)
    $run = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiIssuedDbReader -TimeoutSeconds $TimeoutSeconds -ArgumentList @($Config, $AfterId, $PageSize, $null) -ProgressText 'Reading a CA database (issued certificates)'
    $res = $null
    if ($run.Completed) { $res = @($run.Output | Where-Object { $_ -is [hashtable] }) | Select-Object -First 1 }
    return [pscustomobject]@{ Completed = [bool]$run.Completed; TimedOut = [bool]$run.TimedOut; Errors = @($run.Errors); Result = $res; ElapsedMs = $run.ElapsedMs }
}

function ConvertTo-MspkiIssuedRow {
    <#
    .SYNOPSIS
    Normalises one reader row: { RequestId; Template (AD name when the database holds the template OID); TemplateOid; Requester; CommonName;
    NotBefore; NotAfter; SerialNumber; Status (Issued or Revoked); KeyAlgorithmOid; KeyLength }. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Row, [hashtable]$TemplateOidMap = @{}, [string]$CaName = '')
    $g = { param($k) if ($Row.ContainsKey($k)) { [string]$Row[$k] } else { '' } }
    $tpl = & $g 'certificatetemplate'
    $oid = ''
    if ($tpl -match '^\d+(\.\d+)+$') { $oid = $tpl; if ($TemplateOidMap.ContainsKey($tpl)) { $tpl = [string]$TemplateOidMap[$tpl] } }
    $disp = & $g 'request.disposition'
    $status = $disp; if ($script:MspkiIssuedDisposition.ContainsKey($disp)) { $status = $script:MspkiIssuedDisposition[$disp] }
    return [pscustomobject][ordered]@{
        CA = $CaName; RequestId = (& $g 'request.requestid'); Template = $tpl; TemplateOid = $oid; Requester = (& $g 'request.requestername')
        CommonName = (& $g 'commonname'); NotBefore = (& $g 'notbefore'); NotAfter = (& $g 'notafter'); SerialNumber = (& $g 'serialnumber'); Status = $status
        # PQC-2 (PQ1-2): the key's algorithm identifier and length, for the counts per algorithm (not written to the CSV).
        KeyAlgorithmOid = (& $g 'publickeyalgorithm'); KeyLength = (& $g 'publickeylength')
    }
}

function Get-MspkiIssuedCertificateSummary {
    <#
    .SYNOPSIS
    Summaries of the issued-certificate rows of one CA (IC-04): totals, revoked, expired, expiring within 30, 60 and 90 days (issued, not yet
    expired; cumulative), counts by template, the ten top requesters, and certificates from templates that no CA publishes now. Pure.
    PQC-2 (PQ1-2): ByAlgorithm (every certificate once, by key algorithm with its family, level and class, and how many are still valid)
    and PostQuantumValid (valid post-quantum or composite certificates, split into those issued to this computer, the running account or a
    server of this PKI, which are pilot evidence (FromThisComputerOrAccount), and those issued to other requesters, with the ten top other
    requesters). SelfRequesters holds -like patterns (Get-MspkiSelfRequesterPattern, Get-MspkiPkiServerRequesterPattern); without it nobody
    counts as pilot.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Rows = @(), [DateTime]$Now = (Get-MspkiUtcNow), [AllowEmptyCollection()][string[]]$PublishedTemplates = @(),
        [AllowEmptyCollection()][string[]]$SelfRequesters = @())
    $pub = @{}; foreach ($p in @($PublishedTemplates | Where-Object { $_ })) { $pub[$p.ToLowerInvariant()] = $true }
    $s = [ordered]@{ Total = 0; Issued = 0; Revoked = 0; Expired = 0; Expiring30 = 0; Expiring60 = 0; Expiring90 = 0; ByTemplate = @(); TopRequesters = @(); FromUnpublishedTemplates = $null
        # BUILD-3 F3: certificates still valid now (issued, not revoked, not expired), by template with the latest expiry (decommission readiness).
        Valid = 0; LatestValidNotAfter = ''; ValidByTemplate = @()
        ByAlgorithm = @(); PostQuantumValid = $null }
    $byT = @{}; $byR = @{}; $unpub = @{}; $unpubCount = 0; $vByT = @{}; $vLast = @{}; $vMax = [datetime]::MinValue
    $byA = [ordered]@{}; $pqAll = 0; $pqSelf = 0; $pqOther = @{}
    $self = @($SelfRequesters | Where-Object { $_ })
    $keyCache = @{}
    foreach ($r in @($Rows | Where-Object { $null -ne $_ })) {
        $s.Total++
        $ko = $(if ($null -ne $r.PSObject.Properties['KeyAlgorithmOid']) { [string]$r.KeyAlgorithmOid } else { '' })
        $kl = $(if ($null -ne $r.PSObject.Properties['KeyLength']) { [string]$r.KeyLength } else { '' })
        $kk = '{0}|{1}' -f $ko, $kl
        if (-not $keyCache.ContainsKey($kk)) { $keyCache[$kk] = Get-MspkiIssuedKeyCrypto -Oid $ko -Bits $kl }
        $key = $keyCache[$kk]
        if (-not $byA.Contains($key.Text)) { $byA[$key.Text] = [pscustomobject][ordered]@{ Family = [string]$key.Family; Algorithm = [string]$key.Text; NistCategory = [int]$key.NistCategory; Class = [string]$key.Class; Count = 0; Valid = 0 } }
        $byA[$key.Text].Count++
        $stillValid = $false
        if ($r.Status -eq 'Revoked') { $s.Revoked++ } else { $s.Issued++ }
        $t = [string]$r.Template; if (-not $t) { $t = '(no template)' }
        if (-not $byT.ContainsKey($t)) { $byT[$t] = 0 }; $byT[$t]++
        $q = [string]$r.Requester; if ($q) { if (-not $byR.ContainsKey($q)) { $byR[$q] = 0 }; $byR[$q]++ }
        if ($r.Template -and -not $pub.ContainsKey(([string]$r.Template).ToLowerInvariant())) { $unpubCount++; $unpub[[string]$r.Template] = $true }
        $na = [datetime]::MinValue
        if ([datetime]::TryParse([string]$r.NotAfter, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$na)) {
            if ($na -le $Now) { if ($r.Status -ne 'Revoked') { $s.Expired++ } }
            elseif ($r.Status -ne 'Revoked') {
                $s.Valid++
                $stillValid = $true
                if (-not $vByT.ContainsKey($t)) { $vByT[$t] = 0; $vLast[$t] = [datetime]::MinValue }
                $vByT[$t]++; if ($na -gt $vLast[$t]) { $vLast[$t] = $na }; if ($na -gt $vMax) { $vMax = $na }
                $days = ($na - $Now).TotalDays
                if ($days -le 30) { $s.Expiring30++ }
                if ($days -le 60) { $s.Expiring60++ }
                if ($days -le 90) { $s.Expiring90++ }
            }
        }
        if ($stillValid) {
            $byA[$key.Text].Valid++
            if ($key.Class -in @('PostQuantum', 'Composite')) {
                $pqAll++
                $who = [string]$r.Requester
                $mine = $false; foreach ($pat in $self) { if ($who -like $pat) { $mine = $true; break } }
                if ($mine) { $pqSelf++ }
                else { $wk = $(if ($who) { $who } else { '(no requester recorded)' }); if (-not $pqOther.ContainsKey($wk)) { $pqOther[$wk] = 0 }; $pqOther[$wk]++ }
            }
        }
    }
    $s.ByAlgorithm = @($byA.Values | Sort-Object @{ Expression = { $_.Count }; Descending = $true }, @{ Expression = { $_.Algorithm } })
    $s.PostQuantumValid = [pscustomobject][ordered]@{ Count = $pqAll; FromThisComputerOrAccount = $pqSelf; FromOthers = ($pqAll - $pqSelf)
        OtherRequesters = @($pqOther.Keys | Sort-Object @{ Expression = { $pqOther[$_] }; Descending = $true }, @{ Expression = { $_ } } | Select-Object -First 10 | ForEach-Object { [pscustomobject][ordered]@{ Requester = $_; Count = $pqOther[$_] } }) }
    $s.ByTemplate = @($byT.Keys | Sort-Object @{ Expression = { $byT[$_] }; Descending = $true }, @{ Expression = { $_ } } | ForEach-Object { [pscustomobject][ordered]@{ Template = $_; Count = $byT[$_] } })
    $s.TopRequesters = @($byR.Keys | Sort-Object @{ Expression = { $byR[$_] }; Descending = $true }, @{ Expression = { $_ } } | Select-Object -First 10 | ForEach-Object { [pscustomobject][ordered]@{ Requester = $_; Count = $byR[$_] } })
    $s.FromUnpublishedTemplates = [pscustomobject][ordered]@{ Count = $unpubCount; Templates = @($unpub.Keys | Sort-Object) }
    $s.ValidByTemplate = @($vByT.Keys | Sort-Object @{ Expression = { $vByT[$_] }; Descending = $true }, @{ Expression = { $_ } } | ForEach-Object { [pscustomobject][ordered]@{ Template = $_; Count = $vByT[$_]; LatestNotAfter = $vLast[$_].ToString('yyyy-MM-ddTHH:mm:ssZ') } })
    if ($vMax -gt [datetime]::MinValue) { $s.LatestValidNotAfter = $vMax.ToString('yyyy-MM-ddTHH:mm:ssZ') }
    return [pscustomobject]$s
}

function Get-MspkiIssuedCertificateInventory {
    <#
    .SYNOPSIS
    Reads the issued and revoked certificates of one Enterprise CA, page by page (read-only, time-limited, capped, cancellable).

    .OUTPUTS
    { CA; Config; Status (Read, Truncated, Cancelled, Unsupported, PermissionDenied, NotRead, Timeout, Error); Rows; Truncated; Findings }.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$CA,
        [AllowNull()]$Inventory = $null,
        [ValidateRange(1, 1000000)][int]$MaxRows = 50000,
        [ValidateRange(1, 50000)][int]$PageSize = 5000,
        [int]$TimeoutSeconds = 5,
        [ValidateRange(10, 86400)][int]$TotalTimeLimitSeconds = 900,
        [switch]$SkipNetwork
    )
    $src = @('CA:CertificateAuthority.View')
    $common = @{ Category = 'CA'; Target = [string]$CA.Name; Endpoint = [string]$CA.Config; RelatedCA = [string]$CA.Name; Scope = 'Local'; Sources = $src; Stage = 'Discovery' }
    # Reason (FINISH-1 B2, AUDIT-6A A6A-06): why the status is NotRead (NetworkOff, CaNotRead), so the window never has to guess.
    $out = [pscustomobject][ordered]@{ CA = [string]$CA.Name; Config = [string]$CA.Config; Status = 'NotRead'; Reason = ''; Rows = @(); Truncated = $false; Pages = 0; ElapsedMs = 0; Findings = @() }
    if ($SkipNetwork) {
        $out.Reason = 'NetworkOff'
        Add-MspkiMethodOutcome -Method 'CA:CertificateAuthority.View:Issued' -Outcome 'Skipped' -Detail ('{0}: -SkipNetwork' -f $CA.Config)
        $out.Findings = @(New-MspkiFinding @common -Status 'Skipped' -StatusCode 'NOT_APPLICABLE' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Skipped' } `
            -Message ('The certificates issued by {0} were not read because -SkipNetwork was used.' -f $CA.Name))
        return $out
    }
    if ($null -eq $CA.Properties) {
        $out.Reason = 'CaNotRead'
        $out.Findings = @(New-MspkiFinding @common -Status 'Skipped' -StatusCode 'NOT_APPLICABLE' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Skipped' } `
            -Message ('The certificates issued by {0} were not read: the CA was not read earlier in this run: it is not running, did not answer, or refused this account (the CA findings say which).' -f $CA.Name))
        return $out
    }
    $cfg = [string]$CA.Config
    if ($CA.Properties.PSObject.Properties['ConfigUsed'] -and $CA.Properties.ConfigUsed) { $cfg = [string]$CA.Properties.ConfigUsed }
    $oidMap = @{}
    if ($null -ne $Inventory) { foreach ($t in @($Inventory.Templates | Where-Object { $_ -and $_.Oid })) { $oidMap[[string]$t.Oid] = [string]$t.Name } }
    $pageLimit = [math]::Max(30, $TimeoutSeconds * 6)
    $rows = New-Object System.Collections.ArrayList
    $after = 0L
    $sw = New-MspkiStopwatch
    Write-MspkiLog -Message ('Issued certificates of {0}: reading the CA database read-only (CertificateAuthority.View), pages of {1}, cap {2} rows, {3} s per page, {4} s in all.' -f $cfg, $PageSize, $MaxRows, $pageLimit, $TotalTimeLimitSeconds)
    while ($true) {
        if (Test-MspkiCancelled) { $out.Status = 'Cancelled'; break }
        if ($sw.Elapsed.TotalSeconds -ge $TotalTimeLimitSeconds) { $out.Status = 'Timeout'; break }
        $want = [math]::Min($PageSize, $MaxRows - $rows.Count)
        $p = Invoke-MspkiIssuedCertificatePage -Config $cfg -AfterId $after -PageSize $want -TimeoutSeconds $pageLimit
        $out.Pages++
        if ($p.TimedOut) { $out.Status = 'Timeout'; break }
        if ($null -eq $p.Result) { $out.Status = 'Error'; $out | Add-Member -NotePropertyName 'ErrorText' -NotePropertyValue (@($p.Errors) -join '; ') -Force; break }
        $res = $p.Result
        if ($null -ne $res.Fatal) {
            $hr = [string]$res.Fatal.HResult
            if ($rows.Count -eq 0) {
                if ($hr -eq '80040154') { $out.Status = 'Unsupported' }
                elseif ($script:MspkiHResultClass.ContainsKey($hr) -and $script:MspkiHResultClass[$hr] -eq 'PermissionDenied') { $out.Status = 'PermissionDenied' }
                else { $out.Status = 'Error' }
            }
            else { $out.Status = 'Error' }
            $out | Add-Member -NotePropertyName 'ErrorText' -NotePropertyValue ('0x{0} {1}' -f $hr, $res.Fatal.Message) -Force
            break
        }
        foreach ($r in @($res.Rows)) { [void]$rows.Add((ConvertTo-MspkiIssuedRow -Row $r -TemplateOidMap $oidMap -CaName ([string]$CA.Name))) }
        $after = [int64]$res.LastId
        if (-not $res.More) { $out.Status = 'Read'; break }
        if ($rows.Count -ge $MaxRows) { $out.Status = 'Truncated'; $out.Truncated = $true; break }
    }
    $out.ElapsedMs = [int64]$sw.ElapsedMilliseconds
    $out.Rows = @($rows)
    $outcome = @{ Read = 'Success'; Truncated = 'Success'; Cancelled = 'Cancelled'; Unsupported = 'Unsupported'; PermissionDenied = 'PermissionDenied'; Timeout = 'Timeout'; Error = 'Error' }[$out.Status]
    Add-MspkiMethodOutcome -Method 'CA:CertificateAuthority.View:Issued' -Outcome $outcome -Detail ('{0}: {1} row(s), {2} page(s), status {3}' -f $cfg, $rows.Count, $out.Pages, $out.Status) -ElapsedMs $out.ElapsedMs
    $f = $null
    switch ($out.Status) {
        'Read' {
            $f = New-MspkiFinding @common -Status 'Information' -StatusCode 'OK' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('The certificates issued by {0} were read: {1} issued or revoked certificate(s).' -f $CA.Name, $rows.Count) `
                -Evidence @(('Pages read: {0} (page size {1}), {2} ms' -f $out.Pages, $PageSize, $out.ElapsedMs)) `
                -Notes 'An account that is not a CA administrator or certificate manager may be shown only its own requests, so a short list is not proof that the CA issued little.'
        }
        'Truncated' {
            $f = New-MspkiFinding @common -Status 'Information' -StatusCode 'SIZE_LIMIT' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('The certificates issued by {0} were read up to the cap of {1} rows: the CA holds more. The summaries and issued-certificates.csv cover the first {1} (lowest request ids) only.' -f $CA.Name, $MaxRows) `
                -Evidence @(('Pages read: {0}; last request id read: {1}' -f $out.Pages, $after)) -Notes 'Run again with a higher -IssuedCertificateMaxRows to read more.'
        }
        'Cancelled' {
            $f = New-MspkiFinding @common -Status 'Information' -StatusCode 'NOT_APPLICABLE' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Skipped' } `
                -Message ('Reading the certificates issued by {0} was cancelled after {1} row(s); the summaries are partial.' -f $CA.Name, $rows.Count)
        }
        'Unsupported' {
            Add-MspkiRunLimit -Text 'The CA database reader (part of the AD CS management tools) is not installed on this computer, so the issued-certificate inventory could not be read.'
            $f = New-MspkiFinding @common -Status 'Skipped' -StatusCode 'UNSUPPORTED' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Skipped' } `
                -Message ('The certificates issued by {0} were not read: the CA database reader (part of the AD CS management tools) is not installed on this computer.' -f $CA.Name) `
                -Evidence @('COM class CertificateAuthority.View: not registered (0x80040154)') `
                -Notes 'Needed: the AD CS management tools (RSAT: Active Directory Certificate Services Tools) on the computer that runs the tool, or a run on a CA host, by an account that may read the CA database. Nothing else in the run depends on it.'
        }
        'PermissionDenied' {
            $f = New-MspkiFinding @common -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Skipped' } `
                -Message ('The certificates issued by {0} were not read: the CA refused to let this account read its database.' -f $CA.Name) `
                -Evidence @(('Error: {0}' -f $out.ErrorText)) `
                -Notes ('Needed: {0} (CA console > Properties > Security), which CA administrators and certificate managers have. A normal user may request certificates but not list them.' -f (Get-MspkiRightPhrase -Kind CaRead -Name ([string]$CA.Name)))
        }
        'Timeout' {
            $f = New-MspkiErrorFinding -ErrorInfo (New-MspkiErrorInfo -Class 'Timeout' -Message ('No answer within the time limit ({0} s per page, {1} s in all) after {2} row(s).' -f $pageLimit, $TotalTimeLimitSeconds, $rows.Count)) `
                -Category 'CA' -Target ([string]$CA.Name) -Endpoint $cfg -RelatedCA ([string]$CA.Name) -Sources $src -Scope 'Local' -Action 'reading the issued certificates from the CA database' -UnreachableStatus 'Warning'
        }
        default {
            $f = New-MspkiErrorFinding -ErrorInfo (New-MspkiErrorInfo -Class 'Error' -Message ([string]$out.ErrorText)) -Category 'CA' -Target ([string]$CA.Name) -Endpoint $cfg `
                -RelatedCA ([string]$CA.Name) -Sources $src -Scope 'Local' -Action 'reading the issued certificates from the CA database'
        }
    }
    $out.Findings = @($f)
    return $out
}

function Get-MspkiSelfRequesterPattern {
    <#
    .SYNOPSIS
    PQC-2 (PQ1-2): the requester names under which a CA database records this computer and the running account, as -like patterns:
    the account's own name (DOMAIN\user) and "*\<computer>$" for this computer's account in any domain. Read from Windows, never configured.
    Certificates issued to them are pilot evidence (enrollment works here), not use outside the pilot.
    #>
    [CmdletBinding()]
    param()
    $me = ''
    try { $me = [string][System.Security.Principal.WindowsIdentity]::GetCurrent().Name } catch { $me = '' }
    return @($me, ('*\{0}$' -f $env:COMPUTERNAME))
}

function Get-MspkiPkiServerRequesterPattern {
    <#
    .SYNOPSIS
    The requester names of the PKI's own servers, as -like patterns ("*\<computer>$"): the CA hosts, the NDES hosts, and the computers behind this
    PKI's own CRL, CA certificate, OCSP, CEP, CES and NDES addresses (the canonical name of an alias, from the DNS answers of this run).
    A certificate that a PKI server asked for is pilot work wherever the product runs; without this, the same PKI looked further along
    when it was checked from another computer. A certificate that a PKI service presents still counts as in use (it is seen on the wire).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Inventory, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    $names = New-Object System.Collections.ArrayList
    foreach ($ca in @($Inventory.EnterpriseCAs | Where-Object { $null -ne $_ -and $_.DnsHostName })) { [void]$names.Add([string]$ca.DnsHostName) }
    if ($null -ne $Inventory.PSObject.Properties['NdesHosts']) {
        foreach ($n in @($Inventory.NdesHosts | Where-Object { $_ })) { [void]$names.Add($(if ($n -is [string]) { $n } else { [string]$n.Host })) }
    }
    foreach ($l in @(Get-MspkiLead | Where-Object { $_.Scope -eq 'Local' -and $_.Host -and $_.Kind -in @('CDP', 'AIA', 'FreshestCRL', 'OCSP', 'CEP', 'CES', 'NDES') -and [string]$_.UrlType -ne 'Ldap' })) {
        $h = ConvertTo-MspkiHostName ([string]$l.Host)
        if (-not $SkipNetwork -and $h) {
            $e = Resolve-MspkiDnsEntry -HostName $h -TimeoutMs ([Math]::Max(1000, $TimeoutSeconds * 1000))
            if ($null -ne $e -and [string]$e.Status -eq 'Pass' -and [string]$e.CanonicalName) { $h = [string]$e.CanonicalName }
        }
        [void]$names.Add($h)
    }
    # A computer account is the first label of the host name and a dollar sign. An address (all digits and dots) names no account.
    return @($names | Where-Object { $_ -and $_ -notmatch '^[\d.:]+$' } | ForEach-Object { '*\{0}$' -f ((ConvertTo-MspkiHostName $_) -split '\.')[0] } | Select-Object -Unique)
}

function Invoke-MspkiIssuedCertificateAnalysis {
    <#
    .SYNOPSIS
    The opt-in issued-certificate inventory for every Enterprise CA: { Findings; Rows (all CAs, for the CSV); Summary (for results.json) }.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Discovery, [int]$MaxRows = 50000, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    $inv = $Discovery.Inventory
    $findings = New-Object System.Collections.ArrayList
    $all = New-Object System.Collections.ArrayList
    $published = @()
    try { $pm = Get-MspkiPublishedTemplateMap -Inventory $inv; $published = @($pm.Keys | ForEach-Object { [string]$pm[$_].Name }) } catch { $published = @() }
    $cas = New-Object System.Collections.ArrayList
    $selfReq = @(); try { $selfReq = @(Get-MspkiSelfRequesterPattern | Where-Object { $_ }) } catch { $selfReq = @() }
    try { $selfReq = @(@($selfReq) + @(Get-MspkiPkiServerRequesterPattern -Inventory $inv -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork) | Select-Object -Unique) }
    catch [System.OperationCanceledException] { throw }
    catch { Write-MspkiLog -Level Warning -Message ('The PKI servers'' own requests could not be told apart: {0}' -f $_.Exception.Message) }
    foreach ($ca in @($inv.EnterpriseCAs | Where-Object { $_ -and $_.Name })) {
        $r = Get-MspkiIssuedCertificateInventory -CA $ca -Inventory $inv -MaxRows $MaxRows -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork
        foreach ($f in @($r.Findings)) { [void]$findings.Add($f) }
        foreach ($row in @($r.Rows)) { [void]$all.Add($row) }
        $sum = $null
        if ($r.Status -in @('Read', 'Truncated', 'Cancelled')) {
            $sum = Get-MspkiIssuedCertificateSummary -Rows @($r.Rows) -PublishedTemplates $published -SelfRequesters $selfReq
            $ev = @(('Issued {0}, revoked {1}, expired {2}' -f $sum.Issued, $sum.Revoked, $sum.Expired), ('Expiring within 30 / 60 / 90 days: {0} / {1} / {2}' -f $sum.Expiring30, $sum.Expiring60, $sum.Expiring90),
                ('By template: {0}' -f ((@($sum.ByTemplate) | Select-Object -First 10 | ForEach-Object { '{0} {1}' -f $_.Template, $_.Count }) -join ', ')),
                ('By key algorithm: {0}' -f ((@($sum.ByAlgorithm) | Select-Object -First 10 | ForEach-Object { '{0} {1} ({2} still valid)' -f $_.Algorithm, $_.Count, $_.Valid }) -join ', ')),
                ('From templates that no CA publishes now: {0}{1}' -f $sum.FromUnpublishedTemplates.Count, $(if (@($sum.FromUnpublishedTemplates.Templates).Count) { ' (' + (@($sum.FromUnpublishedTemplates.Templates) -join ', ') + ')' } else { '' })))
            foreach ($f in @($r.Findings)) { $f.Evidence = [string[]](@($f.Evidence) + $ev) }
        }
        [void]$cas.Add([pscustomobject][ordered]@{ CA = $r.CA; Config = $r.Config; Status = $r.Status; Reason = [string]$r.Reason; Rows = @($r.Rows).Count; Truncated = $r.Truncated; Pages = $r.Pages; ElapsedMs = $r.ElapsedMs; Summary = $sum })
    }
    return [pscustomobject][ordered]@{ Findings = @($findings); Rows = @($all); Summary = [pscustomobject][ordered]@{ Requested = $true; MaxRows = $MaxRows; CAs = @($cas) } }
}

function ConvertTo-MspkiIssuedCertificateCsv {
    <#
    .SYNOPSIS
    The text of issued-certificates.csv: CA, request id, template, requester, common name, valid from, valid to, serial number, status.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Rows = @())
    $sb = New-Object System.Text.StringBuilder
    $head = @('CA', 'Request id', 'Template', 'Requester', 'Common name', 'Valid from', 'Valid to', 'Serial number', 'Status')
    [void]$sb.Append((($head | ForEach-Object { ConvertTo-MspkiCsvField $_ }) -join ',')).Append("`r`n")
    foreach ($r in @($Rows | Where-Object { $null -ne $_ })) {
        $vals = @($r.CA, $r.RequestId, $r.Template, $r.Requester, $r.CommonName, $r.NotBefore, $r.NotAfter, $r.SerialNumber, $r.Status)
        [void]$sb.Append((($vals | ForEach-Object { ConvertTo-MspkiCsvField $_ }) -join ',')).Append("`r`n")
    }
    return $sb.ToString()
}
