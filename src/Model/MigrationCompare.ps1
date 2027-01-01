#Requires -Version 5.1
# Migration Planner (NIGHT-2, MIG-1): the before/after comparison (design section 11). PURE: two results (the "before" run, saved before
# the move, and the "after" run) in, one machine-readable comparison out. It never changes the exit code and reads nothing itself.

function Compare-MspkiMigrationRun {
    <#
    .SYNOPSIS
    Compares a "before" and an "after" run for one CA: CA identity (name, key, certificate generations), where it runs, every address of
    the CA answering, CRLs current, the Enrollment Services object and CDP containers, what the after run still finds of the old host, and
    anything that disappeared. Result per item: Same, Moved (an expected change), Answering, Fixed, StoppedAnswering, StillFailing,
    Current, NotCurrent, Leftover, Disappeared, New or NotKnown, with Ok = $true, $false or $null (not known).
    .EXAMPLE
    Compare-MspkiMigrationRun -Before $before -After $after -CAName 'Example Issuing CA'
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Before, [Parameter(Mandatory = $true)]$After, [Parameter(Mandatory = $true)][string]$CAName)
    $items = New-Object System.Collections.ArrayList
    $add = { param($area, $check, $b, $a, $result, $ok, $detail) [void]$items.Add([pscustomobject][ordered]@{ Area = $area; Check = $check; Before = [string]$b; After = [string]$a; Result = $result; Ok = $ok; Detail = [string]$detail }) }
    $subj = { param($r)
        $c = @(Get-MspkiMigrationCandidate -Results $r | Where-Object { @($_.CAs | Where-Object { $_ -ieq $CAName }).Count -gt 0 })
        if ($c.Count) { return $c[0] } return $null
    }
    $sb = & $subj $Before; $sa = & $subj $After
    $tB = ConvertTo-MspkiMigrationDate (Get-MspkiMigrationRunStart $Before)
    $tA = ConvertTo-MspkiMigrationDate (Get-MspkiMigrationRunStart $After)
    if ($null -eq $tA) { $tA = (Get-MspkiUtcNow) }
    if ($null -eq $sb) { & $add 'Identity' 'CA in the before run' '' '' 'NotKnown' $null ('The before run has no CA named {0}.' -f $CAName) }
    if ($null -eq $sa) { & $add 'Identity' 'CA in the after run' '' '' 'Disappeared' $false ('The after run has no CA named {0}: it is not in the directory, or not on a host of this forest.' -f $CAName) }
    $fb = $null; $fa = $null
    if ($null -ne $sb) { $fb = Get-MspkiMigrationCaFacts -Results $Before -Subject $sb -CAName $CAName -Now $(if ($null -ne $tB) { $tB } else { (Get-MspkiUtcNow) }) }
    if ($null -ne $sa) { $fa = Get-MspkiMigrationCaFacts -Results $After -Subject $sa -CAName $CAName -Now $tA }
    if ($null -ne $fb -and $null -ne $fa) {
        # Identity: same key, same certificate, every earlier generation still there.
        $cb = Get-MspkiMigrationFactValue $fb 'ca.cert'; $ca = Get-MspkiMigrationFactValue $fa 'ca.cert'
        if ($cb.State -eq 'Confirmed' -and $ca.State -eq 'Confirmed') {
            $sameKey = ([string]$cb.Value.SubjectKeyId -and [string]$cb.Value.SubjectKeyId -eq [string]$ca.Value.SubjectKeyId)
            & $add 'Identity' 'CA key (subject key identifier)' $cb.Value.SubjectKeyId $ca.Value.SubjectKeyId $(if ($sameKey) { 'Same' } else { 'Changed' }) $sameKey $(if ($sameKey) { 'The CA kept its key: one key, one place.' } else { 'The current CA certificate has another key: the CA was renewed with a new key or rebuilt. A move keeps the key.' })
            $sameCert = ([string]$cb.Value.Thumbprint -eq [string]$ca.Value.Thumbprint)
            & $add 'Identity' 'Current CA certificate' $cb.Value.Thumbprint $ca.Value.Thumbprint $(if ($sameCert) { 'Same' } elseif ($sameKey) { 'Changed' } else { 'Changed' }) $(if ($sameCert) { $true } elseif ($sameKey) { $null } else { $false }) $(if ($sameCert) { '' } elseif ($sameKey) { 'Renewed with the same key: check that this was planned (MR-17).' } else { '' })
        }
        else { & $add 'Identity' 'Current CA certificate' $cb.Value.Thumbprint $ca.Value.Thumbprint 'NotKnown' $null 'Not read in one of the runs.' }
        $gb = @((Get-MspkiMigrationFactValue $fb 'ca.generations').Value | ForEach-Object { [string]$_.Thumbprint })
        $ga = @((Get-MspkiMigrationFactValue $fa 'ca.generations').Value | ForEach-Object { [string]$_.Thumbprint })
        $lost = @($gb | Where-Object { $ga -notcontains $_ })
        & $add 'Identity' 'Certificate generations (serial continuity)' ($gb.Count) ($ga.Count) $(if ($lost.Count) { 'Disappeared' } else { 'Same' }) ($lost.Count -eq 0) $(if ($lost.Count) { 'Not found after: ' + ($lost -join ', ') } else { 'Every generation of the before run is still published.' })
        # Where it runs.
        $hb = [string]$sb.Host; $ha = [string]$sa.Host
        & $add 'Host' 'Host of the CA (Enrollment Services object)' $hb $ha $(if ($hb -ieq $ha) { 'Same' } else { 'Moved' }) $(if ($hb -ieq $ha) { $null } else { $true }) $(if ($hb -ieq $ha) { 'The CA is still on the same host: the move has not happened, or the new server kept the old name.' } else { 'The directory now names the new host.' })
        $caB = @(Get-MspkiMigrationProp (Get-MspkiMigrationProp $After 'Inventory') 'EnterpriseCAs' | Where-Object { $_ -and [string]$_.Name -ieq $CAName })[0]
        if ($null -ne $caB) { $read = [bool](Get-MspkiMigrationProp $caB 'Properties'); & $add 'Host' 'The CA answers on its host' '' $(if ($read) { 'answers' } else { 'did not answer' }) $(if ($read) { 'Answering' } else { 'StoppedAnswering' }) $read '' }
        # Addresses: the before run's addresses of the CA, answering after.
        $rowsB = @{}; foreach ($r in @(Get-MspkiMigrationProp (Get-MspkiMigrationProp (Get-MspkiMigrationProp $Before 'Inventory') 'EndpointTable') 'Rows')) { if ($r.Url) { $rowsB[([string]$r.Url).ToLowerInvariant()] = $r } }
        $rowsA = @{}; foreach ($r in @(Get-MspkiMigrationProp (Get-MspkiMigrationProp (Get-MspkiMigrationProp $After 'Inventory') 'EndpointTable') 'Rows')) { if ($r.Url) { $rowsA[([string]$r.Url).ToLowerInvariant()] = $r } }
        $urlsB = @{}; foreach ($x in @($fb.Addresses)) { $urlsB[([string]$x.Url).ToLowerInvariant()] = $x }
        $urlsA = @{}; foreach ($x in @($fa.Addresses)) { $urlsA[([string]$x.Url).ToLowerInvariant()] = $x }
        foreach ($k in @($urlsB.Keys | Sort-Object)) {
            $x = $urlsB[$k]
            $b = $(if ($rowsB.ContainsKey($k)) { [string]$rowsB[$k].Result } else { '' }); $a = $(if ($rowsA.ContainsKey($k)) { [string]$rowsA[$k].Result } else { '' })
            $res = $(if (-not $a) { 'NotKnown' } elseif ($a -eq 'Pass' -and $b -eq 'Pass') { 'Answering' } elseif ($a -eq 'Pass') { 'Fixed' } elseif ($b -eq 'Pass') { 'StoppedAnswering' } else { 'StillFailing' })
            $ok = $(switch ($res) { 'Answering' { $true } 'Fixed' { $true } 'StoppedAnswering' { $false } 'StillFailing' { $false } default { $null } })
            & $add 'Addresses' ('{0} {1}' -f $x.Kind, $x.Url) $(if ($b) { $b } else { 'not checked' }) $(if ($a) { $a } else { 'not checked' }) $res $ok $(if (-not $a) { 'The after run did not check this address (it was not among its addresses, or the network checks were off). Old certificates still carry it: check it from a client (runbook step V-02).' } elseif ($x.Class -in @('HostName', 'HostAddress', 'DirectoryHostPath')) { 'It names the old host: it must keep answering until ' + $(if ($x.LatestExpiry) { $x.LatestExpiry.Substring(0, 10) } else { 'the latest expiry' }) + '.' } else { '' })
        }
        foreach ($k in @($urlsA.Keys | Where-Object { -not $urlsB.ContainsKey($_) } | Sort-Object)) { $x = $urlsA[$k]; $a = $(if ($rowsA.ContainsKey($k)) { [string]$rowsA[$k].Result } else { 'not checked' }); & $add 'Addresses' ('{0} {1}' -f $x.Kind, $x.Url) 'not there' $a 'New' $(if ($a -eq 'Pass') { $true } elseif ($a -eq 'not checked') { $null } else { $false }) 'An address of the CA that the before run did not have.' }
        # CRL current.
        $crl = Get-MspkiMigrationFactValue $fa 'ca.crl'
        if ($crl.State -eq 'Confirmed') { $cur = ((ConvertTo-MspkiMigrationDate $crl.Value.NextUpdate) -gt $tA); $crlB = Get-MspkiMigrationFactValue $fb 'ca.crl'; & $add 'CRL' 'Base CRL of the CA' $(if ($crlB.State -eq 'Confirmed') { 'number ' + $crlB.Value.Number + ', next update ' + $crlB.Value.NextUpdate } else { 'not read' }) ('number ' + $crl.Value.Number + ', next update ' + $crl.Value.NextUpdate) $(if ($cur) { 'Current' } else { 'NotCurrent' }) $cur $(if ($cur) { '' } else { 'The newest CRL the after run read has expired: publish one from the new host.' }) }
        else { & $add 'CRL' 'Base CRL of the CA' '' 'not read' 'NotKnown' $null $crl.Reason }
        # Directory: CDP host containers of the CA.
        $cdp = { param($r) @(Get-MspkiMigrationProp (Get-MspkiMigrationProp $r 'Inventory') 'CdpObjects' | Where-Object { $_ -and [string]$_.CAName -ieq $CAName } | ForEach-Object { [string]$_.HostName } | Sort-Object -Unique) }
        $cdpB = & $cdp $Before; $cdpA = & $cdp $After
        # LAB-9: a folder with the new server's name is what a move brings; without it the CA has not published there yet.
        $cdpNew = ([string]$hb -ine [string]$ha -and @($cdpA | Where-Object { [string]$_ -ieq (Get-MspkiMigrationShortName $ha) }).Count -gt 0)
        & $add 'Directory' 'CDP host containers that hold a CRL object of the CA' ($cdpB -join ', ') ($cdpA -join ', ') $(if (($cdpB -join '|') -eq ($cdpA -join '|')) { 'Same' } else { 'Moved' }) $(if ($cdpNew) { $true } else { $null }) 'The CA publishes to the container named after its host''s short name; certificates issued before the move read the old one until they run out.'
        # What the after run still finds of the old host.
        if ($hb -and $hb -ine $ha) {
            $short = Get-MspkiMigrationShortName $hb
            $pat = '(?i)\b(' + [regex]::Escape($hb) + '|' + [regex]::Escape($short) + ')\b'
            # FIX-5: a CA's name often holds the name of its first server. The names of the CAs are taken out of the text before it is searched.
            $cas = '(?i)' + ((@(@($CAName) + @(Get-MspkiMigrationProp (Get-MspkiMigrationProp $After 'Inventory') 'EnterpriseCAs' | Where-Object { $_ } | ForEach-Object { [string]$_.Name }) | Where-Object { $_ } | Select-Object -Unique | Sort-Object Length -Descending | ForEach-Object { [regex]::Escape($_) })) -join '|')
            $left = @(Get-MspkiMigrationProp $After 'Findings' | Where-Object { $_ -and [string]$_.Status -notin @('Pass', 'Information') -and (([string]$_.Target + [char]10 + [string]$_.Message) -replace $cas, '<CA>') -match $pat })
            foreach ($f in $left) { & $add 'Leftovers' ([string]$f.Message) '' ([string]$f.Status) 'Leftover' $false ('Finding {0} ({1}) of the after run names the old host.' -f [string]$f.Id, [string]$f.StatusCode) }
            if ($left.Count -eq 0) { & $add 'Leftovers' ('Findings that name the old host ' + $hb) '' 'none' 'Same' $true 'The after run reports nothing about the old host.' }
        }
        # Templates that disappeared.
                $caAfter = @(Get-MspkiMigrationProp (Get-MspkiMigrationProp $After 'Inventory') 'EnterpriseCAs' | Where-Object { $_ -and [string]$_.Name -ieq $CAName })[0]
        $caBefore = @(Get-MspkiMigrationProp (Get-MspkiMigrationProp $Before 'Inventory') 'EnterpriseCAs' | Where-Object { $_ -and [string]$_.Name -ieq $CAName })[0]
        if ($null -ne $caBefore -and $null -ne $caAfter) {
            $gone = @(@($caBefore.Templates) | Where-Object { @($caAfter.Templates) -notcontains $_ })
            & $add 'Templates' 'Templates the CA publishes' (@($caBefore.Templates).Count) (@($caAfter.Templates).Count) $(if ($gone.Count) { 'Disappeared' } else { 'Same' }) ($gone.Count -eq 0) $(if ($gone.Count) { 'No longer published: ' + ($gone -join ', ') } else { '' })
        }
    }
    $n = @{ Ok = @($items | Where-Object { $_.Ok -eq $true }).Count; NotOk = @($items | Where-Object { $_.Ok -eq $false }).Count; NotKnown = @($items | Where-Object { $null -eq $_.Ok }).Count }
    return [pscustomobject][ordered]@{
        Kind = 'MspkiMigrationComparison'; Version = 1; CA = $CAName
        Before = [pscustomobject][ordered]@{ StartedAt = $(if ($null -ne $tB) { $tB.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '' }); Host = $(if ($null -ne $sb) { [string]$sb.Host } else { '' }) }
        After = [pscustomobject][ordered]@{ StartedAt = $tA.ToString('yyyy-MM-ddTHH:mm:ssZ'); Host = $(if ($null -ne $sa) { [string]$sa.Host } else { '' }) }
        Summary = [pscustomobject][ordered]@{ Ok = $n.Ok; NotOk = $n.NotOk; NotKnown = $n.NotKnown; Text = ('{0} as expected, {1} not as expected, {2} not known' -f $n.Ok, $n.NotOk, $n.NotKnown) }
        Items = @($items)
        Note = 'Comparison of two runs; read-only. It never changes the exit code of either run.'
    }
}

function Compare-MspkiMigrationBeforeFile {
    <#
    .SYNOPSIS
    Compares the results file saved before the move with this run, for every CA of a plan: { Comparison; Note }. Never throws, so a bad file
    never costs the plan (FIX-4 of 2026-12-14, C4-10). Note is the plan's BeforeFile line: { State (Read, Unreadable, NotCompared); File; Reason }; without
    a usable file Comparison is $null and the reason says so in one plain sentence.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)]$Plan, [Parameter(Mandatory = $true)]$Results, [long]$MaxBytes = $script:MspkiMigrationFileMaxBytes)
    $read = Read-MspkiMigrationFile -Path $Path -MaxBytes $MaxBytes
    $no = { param([string]$Why, [string]$State = 'Unreadable') [pscustomobject]@{ Comparison = $null; Note = [pscustomobject][ordered]@{ State = $State; File = $read.File; Reason = ('{0} The plan is complete, but no comparison was made.' -f $Why) } } }
    if (-not $read.Ok) { return (& $no $read.Reason) }
    $cas = @(Get-MspkiMigrationProp (Get-MspkiMigrationProp $read.Doc 'Inventory') 'EnterpriseCAs' | Where-Object { $null -ne $_ })
    $nodes = @(Get-MspkiMigrationProp (Get-MspkiMigrationProp (Get-MspkiMigrationProp $read.Doc 'Inventory') 'Hierarchy') 'Hierarchies' | Where-Object { $null -ne $_ })
    if ($cas.Count -eq 0 -and $nodes.Count -eq 0) { return (& $no ('The results file {0} lists no certification authority, so there is nothing to compare with.' -f $read.File)) }
    $names = @($Plan.Plans | ForEach-Object { [string]$_.CA } | Where-Object { $_ })
    if ($names.Count -eq 0) { return (& $no 'This plan is for a server without a certification authority, and the comparison covers certification authorities only.' 'NotCompared') }
    $cmp = $null
    try { $cmp = @(foreach ($n in $names) { Compare-MspkiMigrationRun -Before $read.Doc -After $Results -CAName $n }) }
    catch { return (& $no ('The results file {0} could be read, but parts that the comparison needs are missing or changed.' -f $read.File)) }
    $one = $(if ($cmp.Count -eq 1) { $cmp[0] } else { [pscustomobject]@{ Kind = 'MspkiMigrationComparison'; Items = @($cmp | ForEach-Object { $_.Items }); Summary = $cmp[0].Summary; CA = ((@($cmp | ForEach-Object { $_.CA })) -join ', '); Before = $cmp[0].Before; After = $cmp[0].After } })
    $ri = Get-MspkiMigrationProp $read.Doc 'RunInfo'
    $when = Get-MspkiMigrationShortText (Get-MspkiMigrationProp $ri 'StartedUtc') 40
    return [pscustomobject]@{ Comparison = $one; PerCa = $cmp
        Note = [pscustomobject][ordered]@{ State = 'Read'; File = $read.File; Reason = ('Compared with the run of {0}, from the file {1}.' -f $(if ($when) { $when } else { 'an unknown date' }), $read.File) } }
}