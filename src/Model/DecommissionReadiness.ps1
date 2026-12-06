# BUILD-3 F3: "Decommission readiness" of a CA, from the data the run already has (read-only, no new probe): valid certificates it issued
# (the issued-certificate inventory, when it was read), CA certificates it issued, templates that only it publishes, this computer's
# certificates from it, services that depend on it or run on its host, the directory entries that name it, and an honest list of what
# could not be checked. Verdict: NotReady (something blocks), NotKnown (nothing blocks, but the certificates it issued were not read; FIX-6 A6B-23), ReadyExcept (only clean-up, or a part not checked), NothingFound.
# Advice texts: src/Knowledge/Decommission.psd1. Staged plan: docs/SCENARIOS.md section 10.

function Get-MspkiDecommissionKnowledge {
    [CmdletBinding()]
    param()
    if ($null -eq $script:MspkiDecommissionKnowledge) {
        $script:MspkiDecommissionKnowledge = Import-PowerShellDataFile -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'Knowledge\Decommission.psd1')
    }
    return $script:MspkiDecommissionKnowledge
}

function Get-MspkiDecommissionReadiness {
    <#
    .SYNOPSIS
    Decommission readiness of the CAs of the run (all, or the names given): { SchemaVersion; Requested; CAs = @({ CA; Host; Enterprise;
    Verdict; VerdictText; Reasons; Items = @({ Kind; Name; Detail; Blocking }); NotChecked }) }. Pure: reads the inventory and findings.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [AllowEmptyCollection()][object[]]$Findings = @(), [string[]]$CAName = @(), [DateTime]$Now = (Get-MspkiUtcNow))
    $kb = Get-MspkiDecommissionKnowledge
    $prop = { param($o, $n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    $ecas = @(& $prop $Inventory 'EnterpriseCAs' | Where-Object { $null -ne $_ -and $_.Name })
    $certs = @(& $prop $Inventory 'CACertificates' | Where-Object { $null -ne $_ -and $_.Info })
    $names = New-Object System.Collections.ArrayList
    foreach ($n in @(@($ecas | ForEach-Object { [string]$_.Name }) + @($certs | ForEach-Object { [string]$_.CAName }) | Where-Object { $_ })) { if (-not ($names -contains $n)) { [void]$names.Add($n) } }
    $want = @($CAName | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($want.Count -gt 0) { $names = @($names | Where-Object { $n = $_; @($want | Where-Object { $_ -ieq $n }).Count -gt 0 }) }
    $issued = & $prop $Inventory 'IssuedCertificates'
    $matrix = & $prop $Inventory 'TemplateMatrix'
    $local = & $prop $Inventory 'LocalCertificates'
    $cdp = @(& $prop $Inventory 'CdpObjects' | Where-Object { $null -ne $_ })
    $kra = @(& $prop $Inventory 'Kra' | Where-Object { $null -ne $_ })
    $all = @($Findings | Where-Object { $null -ne $_ })
    $parse = { param($s) $d = [datetime]::MinValue; if ([datetime]::TryParse([string]$s, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$d)) { $d } else { $null } }
    $out = New-Object System.Collections.ArrayList
    foreach ($n in $names) {
        $items = New-Object System.Collections.ArrayList
        $notChecked = New-Object System.Collections.ArrayList
        $add = { param($kind, $name, $detail) [void]$items.Add([pscustomobject][ordered]@{ Kind = $kind; Name = [string]$name; Detail = [string]$detail; Blocking = [bool]$kb.Kinds[$kind].Blocking }) }
        $eca = @($ecas | Where-Object { $_.Name -eq $n }) | Select-Object -First 1
        $caHost = $(if ($null -ne $eca) { ([string]$eca.DnsHostName).ToLowerInvariant() } else { '' })
        $mine = @($certs | Where-Object { $_.CAName -eq $n })
        $skis = @($mine | ForEach-Object { ([string]$_.Info.SubjectKeyId).ToUpperInvariant() } | Where-Object { $_ })
        $latest = ''; $issuedKnown = $false
        # 1. Valid certificates it issued (issued-certificate inventory).
        $ic = $null; if ($null -ne $issued) { $ic = @($issued.CAs | Where-Object { $_.CA -eq $n }) | Select-Object -First 1 }
        if ($null -eq $eca) { [void]$notChecked.Add('The certificates it issued: it is not an Enterprise CA of this forest, so its database cannot be read from here (look on the CA itself).') }
        elseif ($null -eq $issued) { [void]$notChecked.Add('The certificates it issued: the issued-certificate inventory was not asked for (run with -IncludeIssuedCertificates on a computer with the CA database reader, as an account that may read the CA).') }
        elseif ($null -eq $ic -or $ic.Status -notin @('Read', 'Truncated') -or $null -eq $ic.Summary) { [void]$notChecked.Add(('The certificates it issued: the issued-certificate inventory of this CA was not read ({0}).' -f $(if ($null -ne $ic) { $ic.Status } else { 'no result' }))) }
        else {
            $sum = $ic.Summary
            $valid = [int](& $prop $sum 'Valid')
            $latest = [string](& $prop $sum 'LatestValidNotAfter')
            if ($null -ne $sum.PSObject.Properties['Valid']) { $issuedKnown = $true }
            if ($null -eq $sum.PSObject.Properties['Valid']) { [void]$notChecked.Add('The certificates it issued: this result was written by an older version without the count of valid certificates.') }
            elseif ($valid -gt 0) {
                $byT = (@($sum.ValidByTemplate) | ForEach-Object { '{0} {1} (until {2})' -f $_.Template, $_.Count, ([string]$_.LatestNotAfter).Substring(0, 10) }) -join '; '
                & $add 'ValidCertificates' ('{0} valid certificate(s)' -f $valid) ('By template: {0}. The last one expires on {1}.{2}' -f $byT, $latest.Substring(0, 10), $(if ($ic.Status -eq 'Truncated') { ' The inventory stopped at its row cap: there may be more.' } else { '' }))
            }
        }
        # 2. CA certificates it issued (subordinate CAs in the directory).
        foreach ($c in $certs) {
            if ($c.CAName -eq $n -or $c.Info.SelfIssued) { continue }
            $aki = ([string]$c.Info.AuthorityKeyId).ToUpperInvariant()
            if (-not $aki -or $skis -notcontains $aki) { continue }
            $na = & $parse $c.Info.NotAfter
            if ($null -ne $na -and $na -le $Now) { continue }
            & $add 'IssuedCA' ([string]$c.CAName) ('CA certificate {0}, valid until {1}' -f [string]$c.Thumbprint, ([string]$c.Info.NotAfter).Substring(0, 10))
        }
        # 3. Templates that only this CA publishes.
        if ($null -ne $matrix -and $null -ne $matrix.PSObject.Properties['Templates']) {
            $only = @($matrix.Templates | Where-Object { $on = @($_.Cells | Where-Object { $_.State -and $_.State -ne 'None' } | ForEach-Object { [string]$_.CA }); $on.Count -eq 1 -and $on[0] -eq $n } | ForEach-Object { [string]$_.Name } | Sort-Object)
            if ($only.Count -gt 0) { & $add 'TemplatesOnlyHere' ('{0} template(s)' -f $only.Count) ($only -join ', ') }
        }
        elseif ($null -ne $eca) { [void]$notChecked.Add('Templates only this CA publishes: the template matrix is not in this result.') }
        # 4. This computer's certificates from it.
        if ($null -ne $local) {
            foreach ($r in @($local.Rows | Where-Object { $_.IssuedBy -eq $n -and -not $_.Expired })) { & $add 'LocalCertificates' ([string]$r.Subject) ('{0}, template {1}, valid until {2}' -f [string]$r.Stores, [string]$r.Template, ([string]$r.NotAfter).Substring(0, 10)) }
        }
        # 5. Services that depend on it or run on its host.
        if ($null -ne $eca) { foreach ($e in @($eca.EnrollmentServers | Where-Object { $_ -and $_.Url })) { & $add 'Services' ('Enrollment web service (CES, {0})' -f $e.AuthName) ([string]$e.Url) } }
        foreach ($f in @($all | Where-Object { $_.Category -eq 'OCSP' -and $_.Status -in @('Pass', 'Warning', 'Fail') -and [string]$_.RelatedCA -match ('(^|,\s*)' + [regex]::Escape($n) + '(\s*,|$)') })) { & $add 'Services' 'Online Responder for this CA' ([string]$(if ($f.Endpoint) { $f.Endpoint } else { $f.Target })) }
        # BUILD-4 E4 (B4-01): an NDES whose RA certificates this CA issued enrols through it (Test-MspkiNdesCaDependency names it).
        foreach ($f in @($all | Where-Object { $_.Category -eq 'NDES' -and $_.Status -eq 'Pass' -and [string]$_.Message -match ('It issues from (.+, )?' + [regex]::Escape($n) + '(,| \()') })) { & $add 'Services' 'NDES (SCEP) that issues from this CA' ([string]$f.Target) }
        if ($caHost) {
            foreach ($f in @($all | Where-Object { $_.Category -eq 'OCSP' -and $_.Status -in @('Pass', 'Warning', 'Fail') -and [string]$_.Target -ieq $caHost -and [string]$_.RelatedCA -and [string]$_.RelatedCA -notmatch [regex]::Escape($n) })) { & $add 'Services' ('Online Responder on this CA''s host, serving {0}' -f [string]$f.RelatedCA) 'Keep it running (or move it first): the other CA''s certificates name this responder.' }
            foreach ($f in @($all | Where-Object { $_.Category -eq 'WebEnrollment' -and $_.StatusCode -ne 'NOT_DISCOVERED' -and [string]$_.Target -match [regex]::Escape($caHost) })) { & $add 'Services' 'Web Enrollment on this CA''s host' ([string]$f.Target) }
            foreach ($f in @($all | Where-Object { $_.Category -in @('CES', 'CEP') -and $_.StatusCode -eq 'HTTP_401_403' -and [string]$_.Target -ieq $caHost -and $_.Message -like '*found answering on the CA host*' })) { & $add 'Services' 'Enrollment web services answering on this CA''s host (not published)' ([string]$f.Target) }
        }
        # 6. Directory entries that name it (clean-up after the retirement; AIA and CDP stay while its certificates live).
        $keep = $(if ($latest) { ' Keep it until {0} (the last valid certificate it issued expires).' -f $latest.Substring(0, 10) } else { '' })
        if ($null -ne $eca) { & $add 'DirectoryEntries' 'Enrollment Services object' ([string]$eca.DistinguishedName) }
        if (@($mine | Where-Object { $_.InCertificationAuthorities }).Count -gt 0) { & $add 'DirectoryEntries' 'Certification Authorities (trusted root)' 'Remove it last: every computer stops trusting the root.' }
        if (@($mine | Where-Object { $_.InAIA }).Count -gt 0) { & $add 'DirectoryEntries' 'AIA object' ('{0} certificate(s).{1}' -f @($mine | Where-Object { $_.InAIA }).Count, $keep) }
        foreach ($o in @($cdp | Where-Object { $_.CAName -eq $n })) { & $add 'DirectoryEntries' 'CDP object' ('{0}.{1}' -f [string]$o.DistinguishedName, $keep) }
        foreach ($o in @($kra | Where-Object { $_.Name -eq $n })) { & $add 'DirectoryEntries' 'KRA object' ([string]$o.DistinguishedName) }
        if (@($mine | Where-Object { $_.InNTAuth }).Count -gt 0) { & $add 'DirectoryEntries' 'NTAuth value' ('{0} certificate(s); removing it ends smart card and certificate logon with what it issued.' -f @($mine | Where-Object { $_.InNTAuth }).Count) }
        # 7. What this run cannot see at all.
        [void]$notChecked.Add('Certificates held on other computers and devices, and Group Policy settings that name its templates (for example Remote Desktop), are not read by this tool: the issued-certificate inventory is the list to work from.')
        $block = @($items | Where-Object { $_.Blocking })
        # FIX-6 (AUDIT-6B A6B-23): without the count of valid certificates it issued there is no "ready" wording: Not known.
        $verdict = $(if ($block.Count -gt 0) { 'NotReady' } elseif (-not $issuedKnown) { 'NotKnown' } elseif ($items.Count -gt 0 -or $notChecked.Count -gt 1) { 'ReadyExcept' } else { 'NothingFound' })
        $reasons = @($items | Group-Object Kind | ForEach-Object { '{0}: {1}' -f $kb.Kinds[$_.Name].Title, (@($_.Group | ForEach-Object { $_.Name }) -join '; ') })
        [void]$out.Add([pscustomobject][ordered]@{ CA = $n; Host = $caHost; Enterprise = ($null -ne $eca); Verdict = $verdict; VerdictText = [string]$kb.Verdicts[$verdict].Text
                Meaning = [string]$kb.Verdicts[$verdict].Meaning; Reasons = @($reasons); Items = @($items); NotChecked = @($notChecked) })
    }
    return [pscustomobject][ordered]@{ SchemaVersion = 1; Requested = $(if ($want.Count) { $want -join ', ' } else { 'all CAs of the run' }); CAs = @($out) }
}

function ConvertTo-MspkiDecommissionCsv {
    <#
    .SYNOPSIS
    decommission-readiness.csv: one row per item (and per not-checked line) of every CA.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Readiness)
    $rows = New-Object System.Collections.ArrayList
    $kb = Get-MspkiDecommissionKnowledge
    foreach ($c in @($Readiness.CAs)) {
        foreach ($i in @($c.Items)) { [void]$rows.Add([pscustomobject][ordered]@{ CA = $c.CA; Verdict = $c.VerdictText; Kind = $kb.Kinds[$i.Kind].Title; Item = $i.Name; Detail = $i.Detail; 'Blocks retirement' = $(if ($i.Blocking) { 'yes' } else { 'no' }) }) }
        foreach ($x in @($c.NotChecked)) { [void]$rows.Add([pscustomobject][ordered]@{ CA = $c.CA; Verdict = $c.VerdictText; Kind = $kb.Kinds['NotChecked'].Title; Item = ''; Detail = $x; 'Blocks retirement' = 'unknown' }) }
    }
    if ($rows.Count -eq 0) { return 'CA,Verdict,Kind,Item,Detail,Blocks retirement' }
    return (($rows | ConvertTo-Csv -NoTypeInformation) -join "`r`n")
}
