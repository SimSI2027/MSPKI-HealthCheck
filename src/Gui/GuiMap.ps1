# Discovery map, pure side (GX6): the map model from the results graph, its link meanings and path health, the column order that keeps
# link crossings low (barycentre sweeps), the placement, the filtered and clustered views of the full-page map, keyboard neighbours and
# the zoom arithmetic. No WPF here: GuiMapView.ps1 and GuiMapPage.ps1 draw what these functions return. Loaded by GuiMission.ps1.
# Hot loops use hashtables and foreach (no pipelines), so that a 500-object estate lays out in well under 300 ms (tests\GuiMap.Tests.ps1).
# Note: [Array]::Sort($keys, $items) binds to a generic overload in Windows PowerShell 5.1 and sorts a COPY of the items; every call here
# passes [Array] casts so that the items are sorted in place.

$script:MspkiGuiToneWord = @{ Good = 'healthy'; Warn = 'warning'; Bad = 'failing'; Admin = 'could not be checked'; Neutral = 'no finding'; Info = 'information' }
$script:MspkiGuiToneRank = @{ Neutral = 0; Info = 0; Good = 1; Admin = 2; Warn = 3; Bad = 4 }
# Above this many nodes the full-page map collapses the addresses of one host into a counted group (GUI-EXPERIENCE section 7).
$script:MspkiGuiMapClusterThreshold = 120
$script:MspkiGuiMapZoomStops = @(0.25, 0.33, 0.5, 0.67, 0.75, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0, 2.5)
# The scale a new run's full-page map never opens below: its labels stay at 10 px or more (D-06).
$script:MspkiGuiMapFloorScale = 0.84

function Get-MspkiGuiNodeHealth {
    # Worst health-bearing status of an entity's findings: Information and NotApplicable say nothing about health.
    param([AllowEmptyCollection()][string[]]$Statuses = @())
    $best = ''; $rank = -2
    foreach ($s in $Statuses) {
        if ($s -in @('Information', 'NotApplicable', '')) { continue }
        $r = Get-MspkiGuiRank -Kind Status -Value $s
        if ($r -gt $rank) { $rank = $r; $best = $s }
    }
    switch ($best) {
        { $_ -in @('Critical', 'Fail') } { return 'Bad' }
        'Error' { return 'Admin' }
        'Warning' { return 'Warn' }
        'Pass' { return 'Good' }
    }
    return 'Neutral'
}

function Get-MspkiGuiShortHost {
    # The first label of a DNS name ("pki" for pki.alcyone-orbital.example); a name without dots stays as it is.
    param([string]$Name)
    if (-not $Name) { return '' }
    $i = $Name.IndexOf('.')
    if ($i -gt 0) { return $Name.Substring(0, $i) }
    return $Name
}

function Get-MspkiGuiEndpointLabel {
    # A short label for an endpoint URL: the last path part (decoded) for HTTP, the object's CN for LDAP.
    param([string]$Url)
    if (-not $Url) { return '' }
    $u = $Url
    try { $u = [System.Uri]::UnescapeDataString($Url) } catch { $u = $Url }
    if ($u -match '^(?i)ldap://[^/]*/CN=([^,]+)') { return $Matches[1] }
    $path = ($u -replace '^[a-zA-Z]+://[^/]*', '').TrimEnd('/')
    $leaf = ($path -split '/')[-1]
    if (-not $leaf) { $leaf = ($u -replace '^[a-zA-Z]+://', '') -replace '/.*$', '' }
    # F-12: every CEP/CES address ends in service.svc; its folder names the service and the way it authenticates.
    if ($leaf -ieq 'service.svc') {
        $m = [regex]::Match($path, '(?i)_(CEP|CES)_(Kerberos|UsernamePassword|Certificate)/service\.svc$')
        if ($m.Success) {
            $auth = switch ($m.Groups[2].Value.ToLowerInvariant()) { 'kerberos' { 'Kerberos' } 'usernamepassword' { 'user name' } default { 'certificate' } }
            return ('{0} {1} {2}' -f $m.Groups[1].Value.ToUpperInvariant(), [char]0x00B7, $auth)
        }
    }
    return $leaf
}

function Get-MspkiGuiMapDistinctPart {
    <#
    .SYNOPSIS
    GUI-7 W-19: for addresses that would carry the same words on the map, the short part of each address that tells them apart (one
    text per address, in the same order; '' when nothing does). Tried in this order: the folders of a web address (nearest the file
    first), the parts of a directory object's name after the first, what is read from the directory object ("base CRL", "delta CRL"),
    the port, and at last a number. The first one whose values all differ wins. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][string[]]$Urls = @())
    $n = @($Urls).Count
    if ($n -lt 2) { return , ([string[]]@(foreach ($u in @($Urls)) { '' })) }
    $dec = @(foreach ($u in $Urls) { try { [System.Uri]::UnescapeDataString([string]$u) } catch { [string]$u } })
    $cands = New-Object System.Collections.ArrayList
    $seg = @(foreach ($u in $dec) { $p = @(); if ($u -match '^(?i)https?://[^/]*/(.*)$') { $p = @((($Matches[1] -replace '[?#].*$', '').TrimEnd('/')) -split '/'); [array]::Reverse($p) }; , $p })
    for ($i = 1; $i -le 3; $i++) { [void]$cands.Add([string[]]@(foreach ($p in $seg) { if (@($p).Count -gt $i) { [string]$p[$i] } else { '' } })) }
    $rdn = @(foreach ($u in $dec) { $p = @(); if ($u -match '^(?i)ldaps?://[^/]*/([^?]+)') { $p = @($Matches[1] -split '(?<!\\),' | ForEach-Object { ($_ -replace '^\s*[A-Za-z]+=', '').Trim() }) }; , $p })
    for ($i = 1; $i -le 3; $i++) { [void]$cands.Add([string[]]@(foreach ($p in $rdn) { if (@($p).Count -gt $i) { [string]$p[$i] } else { '' } })) }
    $word = @{ certificaterevocationlist = 'base CRL'; deltarevocationlist = 'delta CRL'; cacertificate = 'CA certificate'; crosscertificatepair = 'cross certificate' }
    [void]$cands.Add([string[]]@(foreach ($u in $dec) { if ($u -match '^(?i)ldaps?://[^?]*\?([^?]+)') { $a = [string]$Matches[1]; if ($word.ContainsKey($a.ToLowerInvariant())) { $word[$a.ToLowerInvariant()] } else { $a } } else { '' } }))
    [void]$cands.Add([string[]]@(foreach ($u in $dec) { if ($u -match '^[a-zA-Z]+://[^/:]*:(\d+)') { 'port ' + $Matches[1] } else { '' } }))
    foreach ($c in $cands) {
        $vals = @($c | Where-Object { $_ })
        if ($vals.Count -eq $n -and @($vals | Sort-Object -Unique).Count -eq $n) { return , $c }
    }
    return , ([string[]]@(for ($i = 1; $i -le $n; $i++) { '{0} of {1}' -f $i, $n }))
}

function Get-MspkiGuiWorseTone {
    # The more serious of two tones (Bad > Warn > Admin > Good > Neutral/Info).
    param([string]$A, [string]$B)
    $ra = $(if ($script:MspkiGuiToneRank.ContainsKey($A)) { $script:MspkiGuiToneRank[$A] } else { 0 })
    $rb = $(if ($script:MspkiGuiToneRank.ContainsKey($B)) { $script:MspkiGuiToneRank[$B] } else { 0 })
    if ($rb -gt $ra) { return $B }
    if ($A) { return $A }
    return $B
}

function Get-MspkiGuiMapLinkText {
    <#
    .SYNOPSIS
    What a map link means, in plain words, for its hover text (owner review item 6): who names the address and why, or who serves it,
    or who issued whom, followed by what this run saw on it.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Link, [Parameter(Mandatory = $true)]$From, [Parameter(Mandatory = $true)]$To, [string]$IssuerName = '')
    $a = [string]$From.DisplayName; $b = [string]$To.DisplayName
    switch ([string]$Link.Kind) {
        'chain' { return ('{0} was issued by {1}: {1} signed the certificate of {0}.' -f $b, $a) }
        'unconfirmed' { return [string]$Link.Reason }
        'candidate' { return ('{0} does not name these addresses. This run guessed them at the standard enrollment web service paths on the CA hosts, and none answered as a working service: they are candidates, not confirmed.' -f $a) }
        'enrolls' {
            $s = '{0} gives devices certificates from {1} over SCEP (NDES).' -f $b, $a
            switch ([string]$To.Tone) { 'Bad' { $s += ' It is failing: devices cannot enroll through it.' } 'Warn' { $s += ' It gave a warning in this run.' } 'Good' { $s += ' It answered correctly in this run.' } }
            return $s
        }
        'hostedOn' {
            $s = $(if ([string]$To.Kind -eq 'Directory') { 'Active Directory serves this LDAP address: clients read it from a domain controller.' } else { '{0} serves this address: the address names this host.' -f $b })
            if ($Link.Tone -eq 'Bad') { $s += ' The address failed when this run fetched it from here.' }
            elseif ($Link.Tone -eq 'Warn') { $s += ' The address gave a warning when this run fetched it from here.' }
            return $s
        }
    }
    $kind = [string]$To.KindText
    $cert = ([string]$Link.Via -eq 'certificate')
    $issuer = $(if ($IssuerName) { ' (' + $IssuerName + ')' } else { '' })
    $s = switch -Regex ($kind) {
        '^AIA$' { $(if ($cert) { '{0}''s certificate says to fetch its issuer''s certificate{1} from this address.' -f $a, $issuer } else { '{0} writes this address into the certificates it issues, so that clients can fetch the certificate of {0} from it.' -f $a }) }
        '^CDP$' { $(if ($cert) { '{0}''s certificate says to check revocation (the CRL) at this address.' -f $a } else { '{0} writes this CRL address into the certificates it issues, so that clients check revocation there.' -f $a }) }
        '^OCSP$' { $(if ($cert) { '{0}''s certificate names this OCSP responder: clients can ask it whether a certificate was revoked.' -f $a } else { '{0} writes this OCSP address into the certificates it issues.' -f $a }) }
        '^(CES|CEP|WebEnrollment|Enrollment)$' { 'Computers can request certificates from {0} through this {1} address.' -f $a, $kind }
        default { '{0} names this address.' -f $a }
    }
    switch ([string]$To.Tone) {
        'Bad' { $s += ' When this run checked it, it failed: this is where the chain breaks.' }
        'Warn' { $s += ' When this run checked it, it gave a warning.' }
        'Admin' { $s += ' This run could not check it.' }
        'Good' { $s += ' It answered correctly when this run checked it.' }
    }
    return $s
}

function Get-MspkiGuiMapModel {
    <#
    .SYNOPSIS
    The discovery map as columns of nodes and links, from the results graph: root CAs, issuing CAs, the addresses (AIA, CDP, OCSP,
    enrollment) the CAs publish, and the hosts or the directory that serve them. Each node carries its health tone; each link its kind,
    its path health (Tone Bad or Warn when the address it leads to failed) and its meaning in plain words. Returns $null without a graph.

    .DESCRIPTION
    A CA that is not a root and whose issuer this run could not confirm (its properties were not read, or its issuer's certificate was not
    found) is never left alone: it gets a dashed "issuer not confirmed" link to the only root CA found, or to an "Unknown issuer"
    placeholder when there is no single candidate. -Live leaves that inference out (during a run the CAs are still being read).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Index, [hashtable]$FindingStatus = @{}, [switch]$Live)
    if ($null -eq $Index) { return $null }
    $ent = $Index.Entities
    $byType = @{}
    $outKeys = [string[]]@($Index.Out.Keys)
    [Array]::Sort([Array]$outKeys, [System.Collections.IComparer][StringComparer]::Ordinal)
    foreach ($k in $outKeys) {
        foreach ($r in $Index.Out[$k]) {
            if ($null -eq $r) { continue }
            $t = [string]$r.Type
            if (-not $byType.ContainsKey($t)) { $byType[$t] = New-Object System.Collections.ArrayList }
            [void]$byType[$t].Add($r)
        }
    }
    $relOf = { param($t) if ($byType.ContainsKey($t)) { return $byType[$t] } else { return @() } }
    $entOf = @{}
    $entKeys = [string[]]@($ent.Keys)
    [Array]::Sort([Array]$entKeys, [System.Collections.IComparer][StringComparer]::Ordinal)
    foreach ($k in $entKeys) { $e = $ent[$k]; $t = [string]$e.Type; if (-not $entOf.ContainsKey($t)) { $entOf[$t] = New-Object System.Collections.ArrayList }; [void]$entOf[$t].Add($e) }
    $listOf = { param($t) if ($entOf.ContainsKey($t)) { return $entOf[$t] } else { return @() } }
    $nodes = [ordered]@{}
    $links = New-Object System.Collections.ArrayList
    $linkSeen = @{}
    $addLink = {
        param($from, $to, $kind, $via = '')
        $k = $from + '>' + $to
        if ($from -ne $to -and -not $linkSeen.ContainsKey($k)) { $linkSeen[$k] = $true; [void]$links.Add([pscustomobject]@{ From = $from; To = $to; Kind = $kind; Via = $via; Tone = ''; Text = ''; Reason = ''; Count = 1 }) }
    }
    $newNode = {
        param($id, $eid, $kind, $label, $sub, $glyph, $layer)
        $n = [pscustomobject]@{ Id = $id; EntityId = $eid; Kind = $kind; Label = $label; Sub = $sub; Glyph = $glyph; Members = (New-Object System.Collections.ArrayList); Layer = $layer; CAType = ''; Unread = $false; Owner = ''; Url = ''; KindText = ''; DisplayName = $label; HostId = ''
            Tone = 'Neutral'; FullName = $label; X = 0; Y = 0; AppearMs = 0; ProbeMs = 0; ResultMs = 0; LabelWidth = 0; Order = 0; Explain = ''; Context = $false; Match = $true; Count = 0; SearchText = ''; Expandable = $false
        }
        $nodes[$id] = $n
        return $n
    }

    # CA nodes: one per CA entity; a CA certificate without a CA entity (an offline root) gets one node per subject.
    $certToCa = @{}
    foreach ($r in (& $relOf 'certificateOf')) { $to = [string]$r.To; if ($ent.ContainsKey($to) -and [string]$ent[$to].Type -eq 'CA') { $certToCa[[string]$r.From] = $to } }
    $certNode = @{}
    foreach ($e in (& $listOf 'CACertificate')) {
        $id = [string]$e.Id
        if ($certToCa.ContainsKey($id)) { $certNode[$id] = $certToCa[$id]; continue }
        $subj = [string]$e.Name
        # Audit 4 V-2: a CA certificate whose chain ends at an untrusted root (a look-alike of a real CA) never shares the real CA's node.
        $trust = ''; if ($null -ne $e.Properties -and $null -ne $e.Properties.PSObject.Properties['Trust']) { $trust = [string]$e.Properties.Trust }
        $nid = $(if ($trust) { 'cagroup:untrusted:' + $id.ToLowerInvariant() } else { 'cagroup:' + $subj.ToLowerInvariant() })
        $certNode[$id] = $nid
        if (-not $nodes.Contains($nid)) {
            $cn = $subj; if ($subj -match '(?i)CN=([^,]+)') { $cn = $Matches[1].Trim() }
            $n = & $newNode $nid $id 'CA' $cn $(if ($trust) { $trust } else { 'Certificate only' }) ([string][char]0xEB95) 0
            $role = ''; if ($null -ne $e.Properties -and $null -ne $e.Properties.PSObject.Properties['Role']) { $role = [string]$e.Properties.Role }
            $n.CAType = $role
            # GUI-1 (B2-01): a standalone root known only by its certificate is an offline root; it is expected to be off, and says so.
            if (-not $trust -and $role -eq 'StandaloneRoot') { $n.Sub = 'Offline root, expected off' }
            if ($trust) {
                $n | Add-Member -NotePropertyName Untrusted -NotePropertyValue $true
                $note = ''; if ($null -ne $e.Properties.PSObject.Properties['TrustNote']) { $note = [string]$e.Properties.TrustNote }
                $tp = ''; if ($null -ne $e.Properties.PSObject.Properties['Thumbprint']) { $tp = [string]$e.Properties.Thumbprint }
                $n.Explain = ('{0}: {1}{2}' -f $trust, $note, $(if ($tp) { ' Thumbprint ' + $tp + '.' } else { '' })).Trim()
            }
        }
        [void]$nodes[$nid].Members.Add($id)
    }
    $caEnts = @(& $listOf 'CA')
    $caSorted = [object[]]$caEnts
    $caNames = [string[]]@(foreach ($e in $caEnts) { [string]$e.Name })
    [Array]::Sort([Array]$caNames, [Array]$caSorted, [System.Collections.IComparer][StringComparer]::Ordinal)
    $certsOfCa = @{}
    foreach ($c in $certToCa.Keys) { $ca = $certToCa[$c]; if (-not $certsOfCa.ContainsKey($ca)) { $certsOfCa[$ca] = New-Object System.Collections.ArrayList }; [void]$certsOfCa[$ca].Add($c) }
    foreach ($e in $caSorted) {
        $id = [string]$e.Id
        $hostName = ''; if ($id -match '^ca:([^\\]+)\\') { $hostName = Get-MspkiGuiShortHost -Name $Matches[1] }
        $sub = $(if ($hostName) { 'CA on ' + $hostName } else { 'Enterprise CA' })
        $unread = ($null -ne $e.Properties -and $null -ne $e.Properties.PSObject.Properties['PropertiesRead'] -and -not $e.Properties.PropertiesRead)
        if ($unread) { $sub += ' ' + [string][char]0x00B7 + ' not read' }
        $caType = ''; if ($null -ne $e.Properties -and $null -ne $e.Properties.PSObject.Properties['CAType']) { $caType = [string]$e.Properties.CAType }
        $n = & $newNode $id $id 'CA' ([string]$e.Name) $sub ([string][char]0xEB95) 0
        $n.CAType = $caType; $n.Unread = $unread
        [void]$n.Members.Add($id)
        if ($certsOfCa.ContainsKey($id)) { foreach ($c in $certsOfCa[$id]) { [void]$n.Members.Add($c) } }
    }
    # Chain: issuedBy (certificate -> issuer certificate) gives parent CA node -> child CA node.
    $parent = @{}
    $isParent = @{}
    foreach ($r in (& $relOf 'issuedBy')) {
        $c = [string]$r.From; $p = [string]$r.To
        if ($certNode.ContainsKey($c) -and $certNode.ContainsKey($p) -and $certNode[$c] -ne $certNode[$p]) {
            $parent[$certNode[$c]] = $certNode[$p]
            $isParent[$certNode[$p]] = $true
            & $addLink $certNode[$p] $certNode[$c] 'chain'
        }
    }
    # FINISH-1 B2 (AUDIT-6A A6A-05): "offline root, expected off" only for a root that a CA of this run chains to.
    foreach ($k in @($nodes.Keys)) {
        $cn = $nodes[$k]
        if ([string]$cn.Sub -eq 'Offline root, expected off' -and -not $isParent.ContainsKey($k)) { $cn.Sub = 'Root published in AD, no CA under it' }
    }
    $caIds = @($nodes.Keys)
    $hasRoot = $false
    foreach ($id in $caIds) {
        $d = 0; $cur = $id; $guard = 0
        while ($parent.ContainsKey($cur) -and $guard -lt 8) { $cur = $parent[$cur]; $d++; $guard++ }
        $nodes[$id].Layer = [math]::Min($d, 2)
        if ($d -eq 0 -and [string]$nodes[$id].CAType -notmatch 'Subordinate') { if ($isParent.ContainsKey($id) -or [string]$nodes[$id].CAType -match 'Root') { $hasRoot = $true } }
    }
    # A CA whose chain is unknown (its properties could not be read) sits with the issuing CAs when it is not a root itself.
    $orphans = New-Object System.Collections.ArrayList
    foreach ($id in $caIds) {
        $n = $nodes[$id]
        if ($n.Layer -eq 0 -and -not $isParent.ContainsKey($id) -and ([string]$n.CAType -match 'Subordinate' -or ($hasRoot -and [string]$n.CAType -notmatch 'Root'))) { $n.Layer = 1; [void]$orphans.Add($n) }
    }
    # Owner review item 1: an orphan CA still shows its relationship, as a dashed "issuer not confirmed" link.
    if (-not $Live -and $orphans.Count -gt 0) {
        $roots = @(foreach ($id in $caIds) { $n = $nodes[$id]; if ($n.Layer -eq 0) { $n } })
        $why = { param($n) $(if ($n.Unread) { 'the properties of {0} could not be read, so this run could not see its certificate' -f $n.DisplayName } else { 'the certificate of {0}''s issuer was not found in this run' -f $n.DisplayName }) }
        foreach ($o in $orphans) {
            if ($roots.Count -eq 1) {
                & $addLink $roots[0].Id $o.Id 'unconfirmed'
                $links[$links.Count - 1].Reason = ('Issuer not confirmed: {0}. {1} is the only root CA this run found, so it is the most likely issuer. Read the CA''s properties (run as a user who may read them) to confirm it.' -f (& $why $o), $roots[0].DisplayName)
            }
            else {
                if (-not $nodes.Contains('unknown-issuer')) {
                    $u = & $newNode 'unknown-issuer' '' 'Unknown' 'Unknown issuer' 'Not confirmed' ([string][char]0xE9CE) 0
                }
                & $addLink 'unknown-issuer' $o.Id 'unconfirmed'
                $links[$links.Count - 1].Reason = ('Issuer not confirmed: {0}. This run found {1} root CAs, so it cannot say which one issued it.' -f (& $why $o), $(if ($roots.Count -eq 0) { 'no' } else { [string]$roots.Count }))
                $nodes['unknown-issuer'].Explain = 'This placeholder stands for the issuer of a CA whose chain this run could not read. Hover the dashed link for the reason, or open the CA itself.'
            }
        }
    }
    $caLayers = 0
    foreach ($id in $caIds) { if ($nodes[$id].Layer + 1 -gt $caLayers) { $caLayers = $nodes[$id].Layer + 1 } }
    $epLayer = $caLayers; $hostLayer = $caLayers + 1

    # Batch 2 item 3: an address that no CA, certificate or CRL names, that this run only constructed (a standard CES/CEP path on a proven
    # PKI host) and that never answered is a guess, not an address the CAs publish. It goes into one dashed, collapsed "Candidates (not
    # confirmed)" group instead of the column of published addresses; a constructed address that answered is a real service and stays.
    $isCandidate = {
        param([string]$Id)
        $refs = @(); if ($Index.In.ContainsKey($Id)) { $refs = @(foreach ($x in $Index.In[$Id]) { if ($null -ne $x -and [string]$x.Type -eq 'references') { $x } }) }
        if ($refs.Count -eq 0) { return $false }
        foreach ($x in $refs) {
            $src = @($x.Sources | Where-Object { $_ })
            if ($src.Count -eq 0) { return $false }
            foreach ($s in $src) { if (-not ([string]$s).StartsWith('Constructed', [System.StringComparison]::OrdinalIgnoreCase)) { return $false } }
        }
        if ($Index.Obs.ContainsKey($Id)) { foreach ($o in $Index.Obs[$Id]) { if ($null -ne $o -and [string]$o.Kind -eq 'Seen') { return $false } } }
        return $true
    }
    $cands = [ordered]@{}
    $candOwners = New-Object System.Collections.ArrayList
    # Endpoints: referenced by a CA or one of its certificates.
    $svcKind = @{}
    foreach ($r in (& $relOf 'servedBy')) { $to = [string]$r.To; if ($ent.ContainsKey($to)) { $svcKind[[string]$r.From] = [string]$ent[$to].Properties.Kind } }
    foreach ($r in (& $relOf 'references')) {
        $ep = [string]$r.To
        if (-not $ent.ContainsKey($ep) -or [string]$ent[$ep].Type -ne 'Endpoint') { continue }
        $from = [string]$r.From
        $owner = $(if ($nodes.Contains($from) -and $nodes[$from].Kind -eq 'CA') { $from } elseif ($certNode.ContainsKey($from)) { $certNode[$from] } else { '' })
        if (-not $owner) { continue }
        if (-not $Live -and (& $isCandidate $ep)) { $cands[$ep] = $true; if (-not $candOwners.Contains($owner)) { [void]$candOwners.Add($owner) }; continue }
        if (-not $nodes.Contains($ep)) {
            $e = $ent[$ep]
            $url = [string]$e.Properties.Url; if (-not $url) { $url = [string]$e.Name }
            $kinds = @($e.Properties.Kinds | Where-Object { $_ })
            $kind = $(if ($svcKind.ContainsKey($ep) -and $svcKind[$ep]) { $svcKind[$ep] } elseif ($kinds.Count -gt 0) { [string]$kinds[0] } else { 'Address' })
            $scheme = $(if ($url -match '^([a-zA-Z]+):') { $Matches[1].ToUpperInvariant() } else { '' })
            # A5-17: the words on the node are for people ("Delta CRL over LDAP", not the attribute name); KindText keeps the engine's kind.
            $kindShown = switch ($kind) { 'FreshestCRL' { 'Delta CRL' } 'WebEnrollment' { 'Web Enrollment' } default { $kind } }
            $n = & $newNode $ep $ep 'Endpoint' (Get-MspkiGuiEndpointLabel -Url $url) ('{0}{1}{2}' -f $kindShown, $(if ($scheme) { ' over ' } else { '' }), $scheme) ([string][char]0xE774) $epLayer
            $n.Owner = $owner; $n.Url = $url; $n.KindText = $kind
            [void]$n.Members.Add($ep)
        }
        & $addLink $owner $ep 'publishes' $(if ($certNode.ContainsKey($from)) { 'certificate' } else { 'properties' })
    }
    if ($cands.Count -gt 0) {
        $ids = [string[]]@($cands.Keys); [Array]::Sort([Array]$ids, [System.Collections.IComparer][StringComparer]::Ordinal)
        $urls = @(foreach ($id in $ids) { $u = [string]$ent[$id].Properties.Url; if (-not $u) { $u = [string]$ent[$id].Name }; $u })
        $kinds = @(@(foreach ($id in $ids) { @($ent[$id].Properties.Kinds | Where-Object { $_ }) }) | Sort-Object -Unique)
        $kindText = $(if ($kinds.Count -gt 0) { ($kinds -join '/') + ' ' } else { '' })
        # GUI-2 (A5-31, REVIEW-GUI-1 O6): a short second line, so that it is never cut; which services were guessed is in the full name (the tooltip).
        $cn = & $newNode 'candidates' '' 'Cluster' 'Candidates (not confirmed)' ('{0} guessed address{1}, none answered' -f $ids.Count, $(if ($ids.Count -eq 1) { '' } else { 'es' })) ([string][char]0xE9CE) $epLayer
        $cn.KindText = 'Candidates'; $cn.Count = $ids.Count; $cn.Owner = [string]$candOwners[0]
        $cn.FullName = ('Candidates (not confirmed): {0} guessed {1}address{2}, none answered' -f $ids.Count, $kindText, $(if ($ids.Count -eq 1) { '' } else { 'es' }))
        $cn.SearchText = ' candidates not confirmed ' + ($urls -join ' ')
        $cn.Explain = ('Not published by any CA. This run tried the standard Certificate Enrollment Web Service (CES) and Policy (CEP) paths on the CA hosts, because a PKI host may serve them without naming them anywhere. None of these {0} address{1} answered as a working service, so they are not counted as published addresses: {2}' -f $ids.Count, $(if ($ids.Count -eq 1) { '' } else { 'es' }), (($urls | Select-Object -First 12) -join ', '))
        $cn | Add-Member -NotePropertyName Candidate -NotePropertyValue $true
        foreach ($id in $ids) { [void]$cn.Members.Add($id) }
        foreach ($o in $candOwners) { & $addLink ([string]$o) 'candidates' 'candidate' }
    }
    # Batch 2 item 3: a host is a "Web host" only when a web server answered on it (its Server header, or an HTTP answer seen there).
    $webSeen = {
        param([string]$Id)
        $e = $ent[$Id]
        if ($null -ne $e.Properties -and $null -ne $e.Properties.PSObject.Properties['HttpServer'] -and [string]$e.Properties.HttpServer) { return $true }
        if ($Index.Obs.ContainsKey($Id)) { foreach ($o in $Index.Obs[$Id]) { if ($null -ne $o -and [string]$o.Kind -eq 'Seen' -and [string]$o.Source -eq 'HTTP') { return $true } } }
        return $false
    }
    # Hosts behind the endpoints; LDAP addresses without a host are served by the directory (the forest entity).
    $svcOnHost = @{}
    foreach ($r in (& $relOf 'hostedOn')) { $from = [string]$r.From; if ($ent.ContainsKey($from) -and [string]$ent[$from].Type -eq 'Service') { $svcOnHost[[string]$r.To] = [string]$ent[$from].Properties.Kind } }
    $forest = @(& $listOf 'Forest')
    $forestId = $(if ($forest.Count -gt 0) { [string]$forest[0].Id } else { '' })
    foreach ($ep in @($nodes.Keys)) {
        $en = $nodes[$ep]
        if ($en.Kind -ne 'Endpoint') { continue }
        $hosts = New-Object System.Collections.ArrayList
        if ($Index.Out.ContainsKey($ep)) { foreach ($r in $Index.Out[$ep]) { if ($null -ne $r -and [string]$r.Type -eq 'hostedOn') { [void]$hosts.Add([string]$r.To) } } }
        if ($hosts.Count -eq 0 -and [string]$en.Url -match '^(?i)ldap:///' -and $forestId) { [void]$hosts.Add($forestId) }
        foreach ($h in $hosts) {
            if (-not $ent.ContainsKey($h)) { continue }
            if (-not $nodes.Contains($h)) {
                $e = $ent[$h]
                $isForest = ([string]$e.Type -eq 'Forest')
                $sub = $(if ($isForest) { 'Active Directory' } elseif ($svcOnHost.ContainsKey($h) -and $svcOnHost[$h]) { (Get-MspkiGuiCategoryName -Category ([string]$svcOnHost[$h])) + ' host' } elseif (& $webSeen $h) { 'Web host' } else { 'Host' })
                $n = & $newNode $h $h $(if ($isForest) { 'Directory' } else { 'Host' }) $(if ($isForest) { [string]$e.Name } else { Get-MspkiGuiShortHost -Name ([string]$e.Name) }) $sub $(if ($isForest) { [string][char]0xE8D4 } else { [string][char]0xE968 }) $hostLayer
                [void]$n.Members.Add($h)
            }
            if (-not $en.HostId) { $en.HostId = $h }
            & $addLink $ep $h 'hostedOn'
        }
    }
    # B-3 / P9 (test round 0): an NDES server that this run probed is part of the PKI (it enrolls devices for a CA), so it is on the map,
    # beside the addresses, linked to the issuing CA and to its host. Candidates that were never probed (no DNS name) stay off the map.
    if (-not $Live) {
        $issuing = @(foreach ($id in $caIds) { $n = $nodes[$id]; if ($n.Kind -eq 'CA' -and [int]$n.Layer -eq ($caLayers - 1)) { $n } })
        foreach ($s in @(& $listOf 'Service')) {
            if ($null -eq $s.Properties -or [string]$s.Properties.Kind -ne 'NDES') { continue }
            $cls = [string]$s.Properties.Classification
            if ($cls -notin @('ConfirmedEndpoint', 'FailingEndpoint', 'ReferencedEndpoint', 'ProbableCandidate')) { continue }
            $sid = [string]$s.Id
            $hn = [string]$s.Properties.HostName
            $n = & $newNode $sid $sid 'Endpoint' 'NDES / SCEP' ('NDES on {0}' -f (Get-MspkiGuiShortHost -Name $hn)) ([string][char]0xE772) $epLayer
            $n.KindText = 'NDES'; [void]$n.Members.Add($sid)
            if ($issuing.Count -gt 0) { $n.Owner = [string]$issuing[0].Id; & $addLink $issuing[0].Id $sid 'enrolls' }
            $hid = ''
            if ($Index.Out.ContainsKey($sid)) { $hid = @($Index.Out[$sid] | Where-Object { $null -ne $_ -and [string]$_.Type -eq 'hostedOn' } | ForEach-Object { [string]$_.To }) | Select-Object -First 1 }
            if ($hid -and $ent.ContainsKey($hid)) {
                if (-not $nodes.Contains($hid)) {
                    $h = & $newNode $hid $hid 'Host' (Get-MspkiGuiShortHost -Name ([string]$ent[$hid].Name)) 'NDES host' ([string][char]0xE968) $hostLayer
                    [void]$h.Members.Add($hid)
                }
                $n.HostId = $hid
                & $addLink $sid $hid 'hostedOn'
            }
        }
    }
    # Short labels: the first word every CA name shares (usually the organisation) is left out; the full name stays in the tooltip.
    $labels = @(foreach ($n in $nodes.Values) { if ($n.Kind -eq 'CA') { [string]$n.Label } })
    $prefix = ''
    if ($labels.Count -ge 2) {
        $w = ($labels[0] -split ' ')[0]
        $all = $true
        foreach ($l in $labels) { if (-not ($l.StartsWith($w + ' ') -and ($l -split ' ').Count -ge 3)) { $all = $false; break } }
        if ($w -and $all) { $prefix = $w + ' ' }
    }
    foreach ($n in $nodes.Values) {
        $st = New-Object System.Collections.Generic.List[string]
        foreach ($id in $n.Members) { if ($Index.Findings.ContainsKey($id)) { foreach ($fid in $Index.Findings[$id]) { if ($n.Kind -eq 'CA' -and $FindingStatus.ContainsKey(('#opt:' + [string]$fid))) { continue }; $st.Add([string]$FindingStatus[[string]$fid]) } } }
        $tone = Get-MspkiGuiNodeHealth -Statuses $st.ToArray()
        # A CA whose properties this run could not read was not checked: say so instead of showing "no finding".
        if ($n.Unread -and $tone -in @('Neutral', 'Good')) { $tone = 'Admin' }
        # V-2: a CA that is not trusted here is never drawn as healthy or neutral.
        if ($null -ne $n.PSObject.Properties['Untrusted'] -and $n.Untrusted -and $tone -in @('Neutral', 'Good', 'Admin')) { $tone = 'Warn' }
        $n.Tone = $tone
        if ($n.EntityId -and $ent.ContainsKey([string]$n.EntityId)) { $n.FullName = [string]$ent[[string]$n.EntityId].Name }
        if ($prefix -and $n.Kind -in @('CA', 'Endpoint') -and ([string]$n.Label).StartsWith($prefix)) { $n.Label = ([string]$n.Label).Substring($prefix.Length) }
    }
    # Two addresses with the same label and kind (the same file on two web hosts) get their host in the second line.
    $same = @{}
    foreach ($n in $nodes.Values) { if ($n.Kind -eq 'Endpoint') { $k = [string]$n.Label + '|' + [string]$n.Sub; if (-not $same.ContainsKey($k)) { $same[$k] = New-Object System.Collections.ArrayList }; [void]$same[$k].Add($n) } }
    foreach ($grp in $same.Values) {
        if ($grp.Count -lt 2) { continue }
        foreach ($n in $grp) { if ([string]$n.Url -match '^[a-zA-Z]+://([^/:]+)') { $n.Sub = '{0} {1} {2}' -f $n.Sub, [char]0x00B7, (Get-MspkiGuiShortHost -Name $Matches[1]) } }
    }
    # GUI-7 W-19: addresses that still read the same (three CEP addresses on one host; the base and the delta CRL object of one CA in
    # the directory) get the part of the address that tells them apart.
    $same = @{}
    foreach ($n in $nodes.Values) { if ($n.Kind -eq 'Endpoint') { $k = [string]$n.Label + '|' + [string]$n.Sub; if (-not $same.ContainsKey($k)) { $same[$k] = New-Object System.Collections.ArrayList }; [void]$same[$k].Add($n) } }
    foreach ($grp in $same.Values) {
        if ($grp.Count -lt 2) { continue }
        # FIX-12 V2-02: the function returns ONE array (", $c"); wrapping the call in @() made a one-element array of that array.
        $part = [string[]](Get-MspkiGuiMapDistinctPart -Urls ([string[]]@($grp | ForEach-Object { [string]$_.Url })))
        for ($i = 0; $i -lt $grp.Count; $i++) { if ($i -lt $part.Count -and $part[$i]) { $grp[$i].Sub = '{0} {1} {2}' -f $grp[$i].Sub, [char]0x00B7, $part[$i] } }
    }
    # Path health (owner review item 5) and the meaning of every link (item 6).
    foreach ($l in $links) {
        $a = $nodes[$l.From]; $b = $nodes[$l.To]
        if ($l.Kind -in @('publishes', 'enrolls') -and $b.Tone -in @('Bad', 'Warn')) { $l.Tone = $b.Tone }
        elseif ($l.Kind -eq 'hostedOn' -and $a.Tone -in @('Bad', 'Warn') -and $b.Tone -in @('Bad', 'Warn')) { $l.Tone = $a.Tone }
        $issuer = ''
        if ($l.Kind -eq 'publishes' -and $parent.ContainsKey($l.From)) { $issuer = [string]$nodes[$parent[$l.From]].DisplayName }
        $l.Text = Get-MspkiGuiMapLinkText -Link $l -From $a -To $b -IssuerName $issuer
    }
    $layers = 0
    foreach ($n in $nodes.Values) { if ([int]$n.Layer + 1 -gt $layers) { $layers = [int]$n.Layer + 1 } }
    return [pscustomobject]@{ Nodes = @($nodes.Values); Links = @($links); Layers = $layers }
}

function Get-MspkiGuiMapNeighbourIndex {
    # id -> list of linked ids (both directions), and id -> node.
    param([Parameter(Mandatory = $true)]$Model)
    $nb = @{}; $byId = @{}
    foreach ($n in $Model.Nodes) { $byId[[string]$n.Id] = $n; $nb[[string]$n.Id] = New-Object System.Collections.ArrayList }
    foreach ($l in $Model.Links) {
        $f = [string]$l.From; $t = [string]$l.To
        if ($nb.ContainsKey($f) -and $nb.ContainsKey($t)) { [void]$nb[$f].Add($t); [void]$nb[$t].Add($f) }
    }
    return @{ Nb = $nb; ById = $byId }
}

function Get-MspkiGuiMapCrossing {
    <#
    .SYNOPSIS
    Counts link crossings between columns: two links that join the same pair of columns cross when their ends are in opposite order.
    -By Y uses the laid-out positions, -By Order the column order alone. Counted in O(k log n) per column pair (a Fenwick tree).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model, [ValidateSet('Y', 'Order')][string]$By = 'Y')
    $byLayer = @{}
    foreach ($n in $Model.Nodes) { $l = [int]$n.Layer; if (-not $byLayer.ContainsKey($l)) { $byLayer[$l] = New-Object System.Collections.ArrayList }; [void]$byLayer[$l].Add($n) }
    $rank = @{}
    foreach ($l in $byLayer.Keys) {
        $arr = $byLayer[$l].ToArray()
        $keys = [double[]]@(foreach ($n in $arr) { if ($By -eq 'Y') { [double]$n.Y + [double]$n.Order * 1e-6 } else { [double]$n.Order } })
        [Array]::Sort([Array]$keys, [Array]$arr)
        for ($i = 0; $i -lt $arr.Count; $i++) { $rank[[string]$arr[$i].Id] = $i }
    }
    $layerOf = @{}
    foreach ($n in $Model.Nodes) { $layerOf[[string]$n.Id] = [int]$n.Layer }
    $groups = @{}
    foreach ($lk in $Model.Links) {
        $f = [string]$lk.From; $t = [string]$lk.To
        if (-not $rank.ContainsKey($f) -or -not $rank.ContainsKey($t)) { continue }
        $la = $layerOf[$f]; $lb = $layerOf[$t]
        if ($la -eq $lb) { continue }
        if ($la -gt $lb) { $x = $f; $f = $t; $t = $x; $x = $la; $la = $lb; $lb = $x }
        $gk = '{0}|{1}' -f $la, $lb
        if (-not $groups.ContainsKey($gk)) { $groups[$gk] = New-Object System.Collections.ArrayList }
        [void]$groups[$gk].Add([long]$rank[$f] * 100000 + [long]$rank[$t])
    }
    $total = 0
    foreach ($g in $groups.Values) {
        $keys = [long[]]$g.ToArray()
        [Array]::Sort($keys)
        $size = 2
        foreach ($k in $keys) { $b = [int]($k % 100000) + 2; if ($b -gt $size) { $size = $b } }
        $tree = New-Object 'int[]' ($size + 1)
        $seen = 0
        foreach ($k in $keys) {
            $b = [int]($k % 100000) + 1
            # Earlier links (smaller start) with a larger end cross this one: seen so far minus those with an end <= b.
            $le = 0; $i = $b; while ($i -gt 0) { $le += $tree[$i]; $i -= ($i -band (-$i)) }
            $total += ($seen - $le)
            $i = $b; while ($i -le $size) { $tree[$i]++; $i += ($i -band (-$i)) }
            $seen++
        }
    }
    return $total
}

function Set-MspkiGuiMapOrder {
    <#
    .SYNOPSIS
    Orders the nodes inside each column so that few links cross (owner review item 2): a stable start order (CAs by name, addresses by
    their CA and host, hosts by their first address), then barycentre sweeps down and up the columns; the order with the fewest crossings
    wins. Sets each node's Order (0..n-1 inside its column) and returns the crossing counts before and after.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model, [int]$Sweeps = 4)
    $ix = Get-MspkiGuiMapNeighbourIndex -Model $Model
    $nb = $ix.Nb; $byId = $ix.ById
    $layers = [int]$Model.Layers
    $col = @{}
    foreach ($n in $Model.Nodes) { $l = [int]$n.Layer; if (-not $col.ContainsKey($l)) { $col[$l] = New-Object System.Collections.ArrayList }; [void]$col[$l].Add($n) }
    # Stable start order.
    $order = @{}
    $i = 0
    $cas = @(foreach ($n in $Model.Nodes) { if ($n.Kind -in @('CA', 'Unknown')) { $n } })
    $caKey = [string[]]@(foreach ($n in $cas) { '{0:00}|{1}|{2}' -f [int]$n.Layer, $(if ($n.Kind -eq 'Unknown') { '~' } else { [string]$n.Label }), [string]$n.Id })
    $caArr = [object[]]$cas
    [Array]::Sort([Array]$caKey, [Array]$caArr, [System.Collections.IComparer][StringComparer]::Ordinal)
    foreach ($n in $caArr) { $order[[string]$n.Id] = $i++ }
    $hostKey = @{}
    foreach ($n in $Model.Nodes) {
        if ($n.Kind -ne 'Endpoint' -and $n.Kind -ne 'Cluster') { continue }
        foreach ($t in $nb[[string]$n.Id]) { $h = $byId[$t]; if ($h.Kind -in @('Host', 'Directory')) { $hostKey[[string]$n.Id] = $(if ($h.Kind -eq 'Directory') { ' ' } else { [string]$h.Label }); break } }
    }
    $eps = @(foreach ($n in $Model.Nodes) { if ($n.Kind -in @('Endpoint', 'Cluster')) { $n } })
    $epKey = [string[]]@(foreach ($n in $eps) {
            $o = 99999; if ($n.Owner -and $order.ContainsKey([string]$n.Owner)) { $o = $order[[string]$n.Owner] }
            '{0:00000}|{1}|{2}|{3}|{4}' -f $o, $(if ($hostKey.ContainsKey([string]$n.Id)) { $hostKey[[string]$n.Id] } else { '~' }), [string]$n.KindText, [string]$n.Label, [string]$n.Id
        })
    $epArr = [object[]]$eps
    [Array]::Sort([Array]$epKey, [Array]$epArr, [System.Collections.IComparer][StringComparer]::Ordinal)
    foreach ($n in $epArr) { $order[[string]$n.Id] = $i++ }
    foreach ($n in $Model.Nodes) {
        if ($order.ContainsKey([string]$n.Id)) { continue }
        $m = [double]::MaxValue
        foreach ($t in $nb[[string]$n.Id]) { if ($order.ContainsKey($t) -and $order[$t] -lt $m) { $m = $order[$t] } }
        $order[[string]$n.Id] = $(if ($m -lt [double]::MaxValue) { 100000 + $m } else { 200000 + $i++ })
    }
    $ids = @{}
    $pos = @{}
    foreach ($l in $col.Keys) {
        $arr = $col[$l].ToArray()
        $keys = [double[]]@(foreach ($n in $arr) { [double]$order[[string]$n.Id] })
        [Array]::Sort([Array]$keys, [Array]$arr)
        $ids[$l] = [string[]]@(foreach ($n in $arr) { [string]$n.Id })
        $den = [math]::Max(1, $arr.Count - 1)
        for ($k = 0; $k -lt $arr.Count; $k++) { $pos[[string]$arr[$k].Id] = $k / $den }
    }
    $layerOf = @{}
    foreach ($n in $Model.Nodes) { $layerOf[[string]$n.Id] = [int]$n.Layer }
    $apply = { foreach ($l in $ids.Keys) { $a = $ids[$l]; for ($k = 0; $k -lt $a.Count; $k++) { $byId[$a[$k]].Order = $k } } }
    & $apply
    $before = Get-MspkiGuiMapCrossing -Model $Model -By Order
    $best = $before
    $bestIds = @{}; foreach ($l in $ids.Keys) { $bestIds[$l] = $ids[$l].Clone() }
    $layerList = @($ids.Keys | Sort-Object)
    for ($s = 0; $s -lt $Sweeps -and $best -gt 0; $s++) {
        foreach ($down in @($true, $false)) {
            $seq = $(if ($down) { $layerList } else { @($layerList | Sort-Object -Descending) })
            foreach ($l in $seq) {
                $a = $ids[$l]
                $n = $a.Count
                if ($n -lt 2) { continue }
                $keys = New-Object 'double[]' $n
                for ($k = 0; $k -lt $n; $k++) {
                    $ps = New-Object System.Collections.Generic.List[double]
                    foreach ($t in $nb[$a[$k]]) {
                        $tl = $layerOf[$t]
                        if (($down -and $tl -lt $l) -or (-not $down -and $tl -gt $l)) { $ps.Add($pos[$t]) }
                    }
                    # The median of the linked positions (not the mean): one far-away link does not drag a shared host past its neighbours.
                    $v = $pos[$a[$k]]
                    if ($ps.Count -gt 0) { $pa = $ps.ToArray(); [Array]::Sort($pa); $h = [int][math]::Floor($pa.Count / 2); $v = $(if ($pa.Count % 2 -eq 1) { $pa[$h] } else { ($pa[$h - 1] + $pa[$h]) / 2.0 }) }
                    $keys[$k] = $v + $k * 1e-7
                }
                $copy = [string[]]$a.Clone()
                [Array]::Sort([Array]$keys, [Array]$copy)
                $ids[$l] = $copy
                $den = [math]::Max(1, $n - 1)
                for ($k = 0; $k -lt $n; $k++) { $pos[$copy[$k]] = $k / $den }
            }
        }
        # Counted once per down-and-up sweep; the sweeps stop as soon as one brings no gain.
        & $apply
        $c = Get-MspkiGuiMapCrossing -Model $Model -By Order
        if ($c -lt $best) { $best = $c; foreach ($l in $ids.Keys) { $bestIds[$l] = $ids[$l].Clone() } }
        else { break }
    }
    $ids = $bestIds
    # Batch 2 item 3: the "Candidates (not confirmed)" group always sits at the bottom of its column, apart from the published addresses.
    foreach ($l in @($ids.Keys)) {
        $col = New-Object System.Collections.ArrayList
        foreach ($x in $ids[$l]) { [void]$col.Add($x) }
        $cand = @(foreach ($x in $col) { $n = $byId[$x]; if ($null -ne $n.PSObject.Properties['Candidate'] -and [bool]$n.Candidate) { $x } })
        if ($cand.Count -gt 0) { foreach ($x in $cand) { [void]$col.Remove($x) }; foreach ($x in $cand) { [void]$col.Add($x) }; $ids[$l] = $col.ToArray() }
    }
    & $apply
    return [pscustomobject]@{ Before = $before; After = $best }
}

function Set-MspkiGuiColumnY {
    # Places one column's nodes (already in their order) as close as possible to their wanted Y while keeping the order and a minimum gap:
    # least squares under "y[i+1] >= y[i] + gap" (pool adjacent violators on y - i * gap), then moved inside [Top, Bottom].
    param([object[]]$Nodes, [double[]]$Want, [double]$Gap, [double]$Top, [double]$Bottom)
    $n = $Nodes.Count
    if ($n -eq 0) { return }
    $val = New-Object 'double[]' $n; $wt = New-Object 'int[]' $n; $len = New-Object 'int[]' $n
    $m = 0
    for ($i = 0; $i -lt $n; $i++) {
        $val[$m] = $Want[$i] - $i * $Gap; $wt[$m] = 1; $len[$m] = 1; $m++
        while ($m -gt 1 -and $val[$m - 2] -gt $val[$m - 1]) {
            $w = $wt[$m - 2] + $wt[$m - 1]
            $val[$m - 2] = ($val[$m - 2] * $wt[$m - 2] + $val[$m - 1] * $wt[$m - 1]) / $w
            $wt[$m - 2] = $w; $len[$m - 2] += $len[$m - 1]; $m--
        }
    }
    $k = 0
    for ($b = 0; $b -lt $m; $b++) { for ($j = 0; $j -lt $len[$b]; $j++) { $Nodes[$k].Y = $val[$b] + $k * $Gap; $k++ } }
    $shift = 0.0
    if ($Nodes[0].Y -lt $Top) { $shift = $Top - $Nodes[0].Y }
    if ($Nodes[$n - 1].Y + $shift -gt $Bottom) { $shift = $Bottom - $Nodes[$n - 1].Y }
    if ($Nodes[0].Y + $shift -lt $Top) { $shift = $Top - $Nodes[0].Y }
    foreach ($x in $Nodes) { $x.Y = [math]::Round($x.Y + $shift) }
}

function Set-MspkiGuiMapLayout {
    <#
    .SYNOPSIS
    Places the map nodes in columns (one per layer) and returns the height the canvas needs. The order inside each column comes from
    Set-MspkiGuiMapOrder (few crossings); the busiest column is spread evenly and every other column sits as close as it can to the
    median of its linked nodes, in that order, without overlap.

    .DESCRIPTION
    Overview (default): the columns share -Width; long labels are shortened evenly when it is narrow. -Natural (the full-page map): every
    column gets its labels' own width and the canvas is as wide as it needs (zoom and pan do the rest); the width is in the returned
    model's Width after the call ($Model.Width is set).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model, [double]$Width = 640, [double]$LabelWidth = 150, [switch]$Natural, [double]$Gap = 0,
        # GUI-2 (AUDIT-5 A5-31, the wide screen): with -Natural, the width of the page's view. A map narrower than it spreads its columns
        # over that width (at most 260 px more between two columns), instead of standing as a narrow strip in the middle of the page.
        [double]$FillWidth = 0,
        # GUI-9 (C3B-03): with -Natural and -FillWidth, the scale the page's map never opens below (its readable floor). When the map
        # is a little too wide for the view at that scale, the labels of the last column are shortened (an ellipsis; the tooltip and
        # the accessible name keep the whole name; never below 72 units), so that the right edge of the view cuts no label. A map
        # that is wider than that stays as it is: it is panned.
        [double]$FloorScale = 0)
    $layers = [int]$Model.Layers
    if ($layers -le 0) { return 0 }
    $ord = Set-MspkiGuiMapOrder -Model $Model
    $Model | Add-Member -NotePropertyName Crossings -NotePropertyValue $ord -Force
    $byLayer = @{}
    foreach ($n in $Model.Nodes) { $l = [int]$n.Layer; if (-not $byLayer.ContainsKey($l)) { $byLayer[$l] = New-Object System.Collections.ArrayList }; [void]$byLayer[$l].Add($n) }
    foreach ($l in @($byLayer.Keys)) {
        $arr = $byLayer[$l].ToArray()
        $keys = [int[]]@(foreach ($n in $arr) { [int]$n.Order })
        [Array]::Sort([Array]$keys, [Array]$arr)
        $byLayer[$l] = $arr
    }
    $maxN = 1
    foreach ($a in $byLayer.Values) { if ($a.Count -gt $maxN) { $maxN = $a.Count } }
    $gap = $(if ($Gap -gt 0) { $Gap } elseif ($maxN -le 6) { 44 } elseif ($maxN -le 10) { 38 } else { 32 })
    $top = 24.0
    $height = [math]::Max(200.0, $top * 2 + ($maxN - 1) * $gap)
    $left = 18.0
    # Column widths follow the longest label in each column (estimated at 6.6 px per character of 12 px Segoe UI, at most
    # -LabelWidth); spare width is shared between the columns, and when there is too little the labels are shortened evenly.
    $node = 20.0; $link = $(if ($Natural) { 52.0 } else { 28.0 })
    $want = @{}
    $sumWant = 0.0
    foreach ($l in 0..($layers - 1)) {
        $chars = 0
        if ($byLayer.ContainsKey($l)) { foreach ($n in $byLayer[$l]) { $c = [math]::Max(([string]$n.Label).Length, ([string]$n.Sub).Length); if ($c -gt $chars) { $chars = $c } } }
        $want[$l] = [math]::Min($LabelWidth, [math]::Max(48.0, $chars * 6.6 + 4))
        $sumWant += $want[$l]
    }
    $need = $left + ($layers * ($node + 4)) + (($layers - 1) * $link) + $sumWant
    $scale = 1.0; $extra = 0.0
    if ($Natural) {
        $Width = $need + 24
        if ($FillWidth -gt $Width -and $layers -gt 1) { $extra = [math]::Min(260.0, [math]::Floor(($FillWidth - $Width) / ($layers - 1))); $Width += $extra * ($layers - 1) }
    }
    elseif ($need -gt $Width) { $scale = [math]::Max(0.45, 1.0 - ($need - $Width) / [math]::Max(1.0, $sumWant)) }
    elseif ($layers -gt 1) { $extra = ($Width - $need) / ($layers - 1) }
    # D-09: a gap that many links cross gets wider (at least 160 px above 30 links), so they fan out instead of forming a rope.
    $layerOf = @{}; foreach ($n in $Model.Nodes) { $layerOf[[string]$n.Id] = [int]$n.Layer }
    $pairLinks = @{}
    foreach ($lk in @($Model.Links)) {
        if (-not $layerOf.ContainsKey([string]$lk.From) -or -not $layerOf.ContainsKey([string]$lk.To)) { continue }
        $lo = [math]::Min($layerOf[[string]$lk.From], $layerOf[[string]$lk.To])
        $pairLinks[$lo] = 1 + [int]$pairLinks[$lo]
    }
    $gapAfter = @{}
    foreach ($l in 0..($layers - 1)) {
        $cnt = [int]$pairLinks[$l]
        $gapAfter[$l] = $(if ($Natural -and $cnt -gt 30) { [math]::Min(420.0, [math]::Max(160.0, 52.0 + $cnt * 1.5)) } else { $link })
    }
    if ($Natural -and $FloorScale -gt 0 -and $FillWidth -gt 0) {
        # GUI-9 (C3B-03). The map's objects reach from $left to 5 units before its end; the view is -FillWidth plus 32 px wide and
        # shows them whole when they fit with 4 px of air on each side (Get-MspkiGuiMapOpenX). When they are too wide by no more
        # than the last column's labels can give, those labels get that much less room and end in an ellipsis.
        $last = $layers - 1
        $total = $left
        foreach ($l in 0..$last) { $total += $node + 4 + [math]::Floor($want[$l]); if ($l -lt $last) { $total += $gapAfter[$l] + $extra } }
        $total += $want[$last] - [math]::Floor($want[$last]) + 24
        $over = $total - ((($FillWidth + 32 - 8) / $FloorScale) + $left + 5)
        if ($over -gt 0 -and ($want[$last] - $over) -ge 72) { $want[$last] = [math]::Floor($want[$last] - $over) }
    }
    $colX = @{}
    $x = $left
    foreach ($l in 0..($layers - 1)) { $colX[$l] = $x; $x += $node + 4 + [math]::Floor($want[$l] * $scale) + $gapAfter[$l] + $extra }
    if ($Natural) { $Width = [math]::Max($Width, $colX[$layers - 1] + $node + 4 + $want[$layers - 1] + 24) }
    $nbIx = Get-MspkiGuiMapNeighbourIndex -Model $Model
    $nb = $nbIx.Nb; $byId = $nbIx.ById
    $placed = @{}
    $anchor = -1; $ac = -1
    foreach ($l in 0..($layers - 1)) { if ($byLayer.ContainsKey($l) -and $byLayer[$l].Count -gt $ac) { $ac = $byLayer[$l].Count; $anchor = $l } }
    $list = $byLayer[$anchor]
    $y0 = ($height - ($list.Count - 1) * $gap) / 2.0
    for ($k = 0; $k -lt $list.Count; $k++) { $list[$k].Y = [math]::Round($y0 + $k * $gap); $placed[[string]$list[$k].Id] = $true }
    $sequence = @()
    for ($l = $anchor + 1; $l -lt $layers; $l++) { $sequence += $l }
    for ($l = $anchor - 1; $l -ge 0; $l--) { $sequence += $l }
    foreach ($l in $sequence) {
        if (-not $byLayer.ContainsKey($l)) { continue }
        $arr = $byLayer[$l]
        $wantY = New-Object 'double[]' $arr.Count
        $prev = [double]::NaN
        for ($k = 0; $k -lt $arr.Count; $k++) {
            $ys = New-Object System.Collections.Generic.List[double]
            foreach ($t in $nb[[string]$arr[$k].Id]) { if ($placed.ContainsKey($t)) { $ys.Add([double]$byId[$t].Y) } }
            # The median of the linked positions: one far-away link (a root's own CRL) does not pull a shared host out of its group.
            if ($ys.Count -gt 0) {
                $ya = $ys.ToArray(); [Array]::Sort($ya)
                $wantY[$k] = $(if ($ya.Count % 2 -eq 1) { $ya[[int][math]::Floor($ya.Count / 2)] } else { ($ya[$ya.Count / 2 - 1] + $ya[$ya.Count / 2]) / 2.0 })
            }
            else { $wantY[$k] = $(if ([double]::IsNaN($prev)) { $height / 2.0 } else { $prev + $gap }) }
            $prev = $wantY[$k]
        }
        Set-MspkiGuiColumnY -Nodes $arr -Want $wantY -Gap $gap -Top $top -Bottom ($height - $top)
        foreach ($n in $arr) { $placed[[string]$n.Id] = $true }
    }
    foreach ($n in $Model.Nodes) {
        $l = [int]$n.Layer
        $n.X = [math]::Round($colX[$l])
        $n.LabelWidth = $(if ($Natural) { [math]::Floor($want[$l]) } elseif ($l -eq $layers - 1) { [math]::Floor([math]::Max(48.0, $Width - $colX[$l] - $node - 8)) } else { [math]::Floor($want[$l] * $scale + [math]::Max(0.0, $extra - 8)) })
    }
    $Model | Add-Member -NotePropertyName Width -NotePropertyValue $Width -Force
    $Model | Add-Member -NotePropertyName Height -NotePropertyValue $height -Force
    $Model | Add-Member -NotePropertyName Gap -NotePropertyValue $gap -Force
    return $height
}

function Set-MspkiGuiMapTimeline {
    <#
    .SYNOPSIS
    Sets when each node appears, is probed and shows its health during the build animation (ms), in discovery order:
    CAs layer by layer, then each published address (probed, then graded), each host just after its first address, CAs graded last.
    Returns the total length in ms.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model)
    $t = 0
    $sortY = { param($arr) $a = [object[]]$arr; $k = [double[]]@(foreach ($n in $a) { [double]$n.Y * 1000 + [double]$n.Layer }); [Array]::Sort([Array]$k, [Array]$a); return , $a }
    foreach ($l in 0..2) {
        $cas = & $sortY @(foreach ($n in $Model.Nodes) { if ($n.Kind -in @('CA', 'Unknown') -and [int]$n.Layer -eq $l) { $n } })
        $k = 0
        foreach ($n in $cas) { $n.AppearMs = $t + 60 * $k; $k++ }
        if ($cas.Count -gt 0) { $t += 300 + 60 * ($cas.Count - 1) }
    }
    $t += 100
    $eps = & $sortY @(foreach ($n in $Model.Nodes) { if ($n.Kind -in @('Endpoint', 'Cluster')) { $n } })
    # Long lists build faster, so the whole build stays about 3 to 5 seconds.
    $step = $(if ($eps.Count -le 16) { 110 } else { [math]::Max(12, [math]::Floor(1800 / $eps.Count)) })
    $k = 0
    $last = $t
    $epAt = @{}
    foreach ($n in $eps) { $n.AppearMs = $t + $step * $k; $n.ProbeMs = $n.AppearMs + 100; $n.ResultMs = $n.AppearMs + 1000; $last = $n.ResultMs; $epAt[[string]$n.Id] = $n.AppearMs; $k++ }
    $first = @{}
    foreach ($l in $Model.Links) { if ($epAt.ContainsKey([string]$l.From)) { $to = [string]$l.To; $v = $epAt[[string]$l.From]; if (-not $first.ContainsKey($to) -or $first[$to] -gt $v) { $first[$to] = $v } } }
    foreach ($n in $Model.Nodes) {
        if ($n.Kind -notin @('Host', 'Directory')) { continue }
        $n.AppearMs = $(if ($first.ContainsKey([string]$n.Id)) { $first[[string]$n.Id] + 250 } else { $last })
        $n.ResultMs = $n.AppearMs + 300
    }
    $k = 0
    $caAll = [object[]]@(foreach ($n in $Model.Nodes) { if ($n.Kind -in @('CA', 'Unknown')) { $n } })
    $ck = [double[]]@(foreach ($n in $caAll) { [double]$n.Layer * 100000 + [double]$n.Y })
    [Array]::Sort([Array]$ck, [Array]$caAll)
    foreach ($n in $caAll) { $n.ResultMs = [math]::Max($last, $t) + 150 + 60 * $k; $k++ }
    $max = 0
    foreach ($n in $Model.Nodes) { $v = [math]::Max([int]$n.ResultMs, [int]$n.AppearMs); if ($v -gt $max) { $max = $v } }
    return ($max + 300)
}

function Test-MspkiGuiMapNodeMatch {
    # True when every typed word is in the node's label, full name, second line, address or (for a group) one of its members.
    param([Parameter(Mandatory = $true)]$Node, [AllowEmptyString()][string]$Text)
    if (-not $Text -or -not $Text.Trim()) { return $true }
    $hay = ('{0} {1} {2} {3} {4}' -f $Node.Label, $Node.FullName, $Node.Sub, $Node.Url, $(if ($null -ne $Node.PSObject.Properties['SearchText']) { $Node.SearchText } else { '' })).ToLowerInvariant()
    foreach ($w in ($Text.Trim().ToLowerInvariant() -split '\s+')) { if ($w -and -not $hay.Contains($w)) { return $false } }
    return $true
}

function Get-MspkiGuiMapView {
    <#
    .SYNOPSIS
    The full-page map's view of a model: the focus on one CA, the status and type filters, "only problems", automatic groups of the
    addresses a host serves (above -Threshold nodes, expandable one by one) and the search marks. Returns a new model (the base model is
    never changed), with Total, Hidden, Groups and Matches counts, ready for Set-MspkiGuiMapLayout -Natural.

    .DESCRIPTION
    A node that does not pass a status filter but leads to one that does (its CA, the CA's issuer) stays on the map as Context, so a
    problem is never shown without the path to it. Search does not hide anything: non-matching nodes are dimmed by the window.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Model,
        [ValidateSet('All', 'Bad', 'Warn', 'Admin', 'Good', 'Neutral')][string]$Status = 'All',
        [ValidateSet('All', 'CA', 'Endpoint', 'Host')][string]$Type = 'All',
        [switch]$OnlyProblems,
        [string]$FocusId = '',
        [hashtable]$Expanded = @{},
        [int]$Threshold = $script:MspkiGuiMapClusterThreshold,
        [AllowEmptyString()][string]$Search = ''
    )
    $ix = Get-MspkiGuiMapNeighbourIndex -Model $Model
    $byId = $ix.ById
    $up = @{}; $down = @{}
    foreach ($n in $Model.Nodes) { $up[[string]$n.Id] = New-Object System.Collections.ArrayList; $down[[string]$n.Id] = New-Object System.Collections.ArrayList }
    foreach ($l in $Model.Links) { if ($byId.ContainsKey([string]$l.From) -and $byId.ContainsKey([string]$l.To)) { [void]$up[[string]$l.To].Add([string]$l.From); [void]$down[[string]$l.From].Add([string]$l.To) } }
    $keep = @{}
    foreach ($n in $Model.Nodes) { $keep[[string]$n.Id] = $true }
    # Focus on one CA: the CA, the CAs it issued, their addresses and hosts, and its own issuers (without their addresses).
    if ($FocusId -and $byId.ContainsKey($FocusId)) {
        $keep = @{}
        $stack = New-Object System.Collections.Stack
        $stack.Push($FocusId)
        while ($stack.Count -gt 0) { $c = [string]$stack.Pop(); if ($keep.ContainsKey($c)) { continue }; $keep[$c] = $true; foreach ($d in $down[$c]) { $stack.Push($d) } }
        $c = $FocusId; $guard = 0
        while ($guard -lt 8) { $p = @(foreach ($u in $up[$c]) { if ($byId[$u].Kind -in @('CA', 'Unknown')) { $u } }); if ($p.Count -eq 0) { break }; $c = $p[0]; $keep[$c] = $true; $guard++ }
    }
    $kindOk = {
        param($n)
        switch ($Type) { 'CA' { return ($n.Kind -in @('CA', 'Unknown')) } 'Endpoint' { return ($n.Kind -eq 'Endpoint') } 'Host' { return ($n.Kind -in @('Host', 'Directory')) } }
        return $true
    }
    $statusOk = {
        param($n)
        if ($OnlyProblems -and $n.Tone -notin @('Bad', 'Warn', 'Admin')) { return $false }
        if ($Status -ne 'All' -and [string]$n.Tone -ne $Status) { return $false }
        return $true
    }
    $filtered = ($Status -ne 'All' -or $OnlyProblems -or $Type -ne 'All')
    $show = @{}; $context = @{}
    foreach ($n in $Model.Nodes) {
        $id = [string]$n.Id
        if (-not $keep.ContainsKey($id)) { continue }
        if ((& $kindOk $n) -and (& $statusOk $n)) { $show[$id] = $true }
    }
    # The path to every shown problem stays as context (a host's addresses, an address's CA, the CA's issuers); not for a plain type filter.
    if ($Status -ne 'All' -or $OnlyProblems) {
        foreach ($id in @($show.Keys)) {
            $stack = New-Object System.Collections.Stack
            foreach ($u in $up[$id]) { $stack.Push($u) }
            while ($stack.Count -gt 0) {
                $c = [string]$stack.Pop()
                if ($show.ContainsKey($c) -or $context.ContainsKey($c) -or -not $keep.ContainsKey($c)) { continue }
                $context[$c] = $true
                foreach ($u in $up[$c]) { $stack.Push($u) }
            }
        }
    }
    $copy = @{}
    $nodes = New-Object System.Collections.ArrayList
    foreach ($n in $Model.Nodes) {
        $id = [string]$n.Id
        if (-not ($show.ContainsKey($id) -or $context.ContainsKey($id))) { continue }
        $c = $n.PSObject.Copy()
        $c.Context = $context.ContainsKey($id)
        $copy[$id] = $c
        [void]$nodes.Add($c)
    }
    $links = New-Object System.Collections.ArrayList
    foreach ($l in $Model.Links) { if ($copy.ContainsKey([string]$l.From) -and $copy.ContainsKey([string]$l.To)) { [void]$links.Add($l.PSObject.Copy()) } }
    # Groups: above the threshold, the addresses one host serves become one counted node ("14 addresses on pki"), unless expanded.
    $groups = 0
    if ($nodes.Count -gt $Threshold) {
        $byHost = @{}
        foreach ($c in $nodes) { if ($c.Kind -eq 'Endpoint' -and $c.HostId -and $copy.ContainsKey([string]$c.HostId) -and -not $Expanded.ContainsKey([string]$c.HostId)) { $h = [string]$c.HostId; if (-not $byHost.ContainsKey($h)) { $byHost[$h] = New-Object System.Collections.ArrayList }; [void]$byHost[$h].Add($c) } }
        $hostIds = [string[]]@($byHost.Keys); [Array]::Sort([Array]$hostIds, [System.Collections.IComparer][StringComparer]::Ordinal)
        $gone = @{}
        foreach ($h in $hostIds) {
            $members = $byHost[$h]
            if ($members.Count -lt 3) { continue }
            $hn = $copy[$h]
            $gid = 'cluster:' + $h
            $tone = 'Neutral'; $sb = New-Object System.Text.StringBuilder
            $kinds = @{}
            foreach ($m in $members) { $tone = Get-MspkiGuiWorseTone -A $tone -B ([string]$m.Tone); $gone[[string]$m.Id] = $gid; [void]$sb.Append(' ').Append($m.Label).Append(' ').Append($m.Url); $kinds[[string]$m.KindText] = $true }
            $kindText = $(if ($kinds.Count -eq 1) { @($kinds.Keys)[0] + ' ' } else { '' })
            $word = $(if ([string]$hn.Kind -eq 'Directory') { 'LDAP' } else { 'web' })
            $g = [pscustomobject]@{
                Id = $gid; EntityId = ''; Kind = 'Cluster'; Label = ('{0} {1}{2} addresses' -f $members.Count, $kindText, $word); Sub = ('on {0} {1} select to expand' -f $hn.Label, [char]0x00B7); Glyph = [string][char]0xE8B7
                Members = (New-Object System.Collections.ArrayList); Layer = [int]$members[0].Layer; CAType = ''; Unread = $false; Owner = [string]$members[0].Owner; Url = ''; KindText = 'Group'; DisplayName = ('{0} addresses on {1}' -f $members.Count, $hn.Label); HostId = $h
                Tone = $tone; FullName = ('{0} addresses served by {1}' -f $members.Count, $hn.FullName); X = 0; Y = 0; AppearMs = 0; ProbeMs = 0; ResultMs = 0; LabelWidth = 0; Order = 0
                Context = $false; Match = $true; Count = $members.Count; SearchText = $sb.ToString(); Expandable = $true
            }
            foreach ($m in $members) { [void]$g.Members.Add([string]$m.Id) }
            $copy[$gid] = $g
            [void]$nodes.Add($g)
            $groups++
        }
        if ($groups -gt 0) {
            $nodes = [System.Collections.ArrayList]@(foreach ($c in $nodes) { if (-not $gone.ContainsKey([string]$c.Id)) { $c } })
            $merged = @{}
            $newLinks = New-Object System.Collections.ArrayList
            foreach ($l in $links) {
                $f = [string]$l.From; $t = [string]$l.To
                if ($gone.ContainsKey($f)) { $f = $gone[$f] }
                if ($gone.ContainsKey($t)) { $t = $gone[$t] }
                if ($f -eq [string]$l.From -and $t -eq [string]$l.To) { [void]$newLinks.Add($l); continue }
                $k = $f + '>' + $t
                if ($merged.ContainsKey($k)) { $merged[$k].Tone = Get-MspkiGuiWorseTone -A ([string]$merged[$k].Tone) -B ([string]$l.Tone); $merged[$k].Count++; continue }
                $nl = [pscustomobject]@{ From = $f; To = $t; Kind = $l.Kind; Via = $l.Via; Tone = [string]$l.Tone; Text = ''; Reason = ''; Count = 1 }
                $merged[$k] = $nl
                [void]$newLinks.Add($nl)
            }
            foreach ($nl in $merged.Values) {
                $a = $copy[[string]$nl.From]; $b = $copy[[string]$nl.To]
                $nl.Text = $(if ($nl.Kind -eq 'hostedOn') { '{0} serves these {1} addresses.' -f $b.DisplayName, $a.Count } else { '{0} names {1} of these addresses in its certificates or properties.' -f $a.DisplayName, $nl.Count })
                if ($nl.Tone -eq 'Bad') { $nl.Text += ' At least one failed when this run checked it.' } elseif ($nl.Tone -eq 'Warn') { $nl.Text += ' At least one gave a warning.' }
            }
            $links = $newLinks
        }
    }
    # Columns that ended up empty are closed up.
    $used = @{}
    foreach ($c in $nodes) { $used[[int]$c.Layer] = $true }
    $map = @{}; $k = 0
    for ($l = 0; $l -lt [int]$Model.Layers; $l++) { if ($used.ContainsKey($l)) { $map[$l] = $k; $k++ } }
    foreach ($c in $nodes) { $c.Layer = $map[[int]$c.Layer] }
    $hits = 0
    foreach ($c in $nodes) { $c.Match = Test-MspkiGuiMapNodeMatch -Node $c -Text $Search; if ($Search -and $c.Match) { $hits++ } }
    return [pscustomobject]@{
        Nodes = @($nodes); Links = @($links); Layers = $k
        Total = @($Model.Nodes).Count; Shown = $nodes.Count; Hidden = (@($Model.Nodes).Count - $nodes.Count); Groups = $groups; Matches = $hits; Filtered = ($filtered -or [bool]$FocusId)
    }
}

function Find-MspkiGuiMapNeighbor {
    <#
    .SYNOPSIS
    Keyboard navigation on the map: the node above or below in the same column, or in the next column to the left or right (a linked
    node when there is one, otherwise the nearest by height); Home and End go to the first and last node of the column. Without a current
    node, the first node of the first column. Returns the node id, or the current id when there is nowhere to go.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model, [AllowEmptyString()][string]$Id, [ValidateSet('Up', 'Down', 'Left', 'Right', 'Home', 'End')][string]$Direction)
    $nodes = @($Model.Nodes)
    if ($nodes.Count -eq 0) { return '' }
    $byId = @{}; foreach ($n in $nodes) { $byId[[string]$n.Id] = $n }
    $colOf = { param($l) $a = [object[]]@(foreach ($n in $nodes) { if ([int]$n.Layer -eq $l) { $n } }); $k = [double[]]@(foreach ($n in $a) { [double]$n.Y }); [Array]::Sort([Array]$k, [Array]$a); return , $a }
    if (-not $Id -or -not $byId.ContainsKey($Id)) {
        for ($l = 0; $l -lt [int]$Model.Layers; $l++) { $c = & $colOf $l; if ($c.Count -gt 0) { return [string]$c[0].Id } }
        return [string]$nodes[0].Id
    }
    $cur = $byId[$Id]
    $col = & $colOf ([int]$cur.Layer)
    $i = [array]::IndexOf($col, $cur)
    switch ($Direction) {
        'Up' { if ($i -gt 0) { return [string]$col[$i - 1].Id }; return $Id }
        'Down' { if ($i -lt $col.Count - 1) { return [string]$col[$i + 1].Id }; return $Id }
        'Home' { return [string]$col[0].Id }
        'End' { return [string]$col[$col.Count - 1].Id }
    }
    $step = $(if ($Direction -eq 'Left') { -1 } else { 1 })
    for ($l = [int]$cur.Layer + $step; $l -ge 0 -and $l -lt [int]$Model.Layers; $l += $step) {
        $c = & $colOf $l
        if ($c.Count -eq 0) { continue }
        $linked = @{}
        foreach ($lk in $Model.Links) { if ([string]$lk.From -eq $Id) { $linked[[string]$lk.To] = $true } elseif ([string]$lk.To -eq $Id) { $linked[[string]$lk.From] = $true } }
        $best = $null; $bd = [double]::MaxValue
        foreach ($pass in 1, 2) {
            foreach ($n in $c) {
                if ($pass -eq 1 -and -not $linked.ContainsKey([string]$n.Id)) { continue }
                $d = [math]::Abs([double]$n.Y - [double]$cur.Y)
                if ($d -lt $bd) { $bd = $d; $best = $n }
            }
            if ($null -ne $best) { break }
        }
        return [string]$best.Id
    }
    return $Id
}

function Get-MspkiGuiMapFit {
    <#
    .SYNOPSIS
    The zoom and offset that fit a map of -ContentWidth x -ContentHeight into a view (with a margin), never above 100 % so that a small
    estate is not blown up, and never below the smallest zoom stop.
    #>
    [CmdletBinding()]
    param([double]$ContentWidth, [double]$ContentHeight, [double]$ViewWidth, [double]$ViewHeight, [double]$Margin = 16)
    if ($ContentWidth -le 0 -or $ContentHeight -le 0 -or $ViewWidth -le 0 -or $ViewHeight -le 0) { return [pscustomobject]@{ Scale = 1.0; X = 0.0; Y = 0.0 } }
    $s = [math]::Min(($ViewWidth - 2 * $Margin) / $ContentWidth, ($ViewHeight - 2 * $Margin) / $ContentHeight)
    $s = [math]::Max($script:MspkiGuiMapZoomStops[0], [math]::Min(1.0, $s))
    return [pscustomobject]@{ Scale = $s; X = [math]::Round(($ViewWidth - $ContentWidth * $s) / 2.0); Y = [math]::Round([math]::Max($Margin, ($ViewHeight - $ContentHeight * $s) / 2.0)) }
}

function Get-MspkiGuiMapOpenY {
    <#
    .SYNOPSIS
    FINISH-1 B2 (AUDIT-6A A6A-15): where (px, the map's vertical offset) a full-page map that is taller than its view opens. At the
    minimum window size it opened at its top with the "Root CAs" and "Issuing CAs" columns empty: every CA was further down. Rule:
    the top, while every CA is on show from there (the captions stay in view); otherwise centred on the CAs, never with the first
    CA above the view and never past the end of the map. The top also when the map has no CA.
    -Top: where the map starts on its canvas (the height of the captions); a node's centre on the canvas is its Y plus this.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Model, [double]$Scale = 1.0, [double]$ViewHeight = 0, [double]$ContentHeight = 0, [double]$Top = 36, [double]$Half = 30)
    $topY = 8.0
    if ($null -eq $Model -or $Scale -le 0 -or $ViewHeight -le 0) { return $topY }
    $ys = @(foreach ($n in @($Model.Nodes)) { if ($null -ne $n -and [string]$n.Kind -in @('CA', 'Unknown')) { [double]$n.Y + $Top } })
    if ($ys.Count -eq 0) { return $topY }
    $min = ($ys | Measure-Object -Minimum).Minimum
    $max = ($ys | Measure-Object -Maximum).Maximum
    if (($topY + ($max + $Half) * $Scale) -le $ViewHeight) { return $topY }
    $y = $ViewHeight / 2.0 - (($min + $max) / 2.0) * $Scale
    $y = [math]::Max($y, $topY - ($min - $Half) * $Scale)
    if ($ContentHeight -gt 0) { $y = [math]::Max($y, $ViewHeight - $ContentHeight * $Scale) }
    return [double][math]::Floor([math]::Min($topY, $y))
}

function Get-MspkiGuiMapSnapY {
    <#
    .SYNOPSIS
    GUI-8 (V2-09): a map taller than its view opened with a node half under the filter bar (the top edge of the view cut it). Given the
    vertical offset the map would open at, returns an offset at which no node is cut by the top edge: the map moves down until the cut
    node is whole, or up until it is out of view, whichever moves less and cuts nothing else. The columns of the map have different
    rows, so every candidate is tried against every node. -Centers: the centre of each node on the canvas (its Y plus the map's top).
    -KeepTop: the canvas Y that must stay in view (the top of the first CA; -1 for none; given up when no clean offset keeps it). The
    offset never exceeds -MaxY (the map never opens below its own top). Pure.
    #>
    [CmdletBinding()]
    param([double]$Y, [double]$Scale = 1.0, [AllowEmptyCollection()][double[]]$Centers = @(), [double]$Half = 26, [double]$Margin = 10, [double]$MaxY = 8, [double]$KeepTop = -1,
        # GUI-9 (C3B-03): how far each node reaches above and below its centre (one number per centre). Without them every node
        # reaches -Half both ways.
        [AllowEmptyCollection()][double[]]$Above = @(), [AllowEmptyCollection()][double[]]$Below = @())
    if ($Scale -le 0 -or $null -eq $Centers -or $Centers.Count -eq 0) { return $Y }
    # GUI-9 (C3B-03): the first version tried a few offsets near each node and kept the one with the fewest cut nodes. In a dense
    # column (a row every 46 units, each node 52 high by the old count) none of them was clean, and a real estate opened with its
    # first address under the filter bar. Now the answer is exact: every node forbids the offsets between "its bottom on the
    # edge" (lo) and "its top on the edge" (hi); the offsets no node forbids are the gaps between those stretches, and the nearest
    # whole-pixel offset inside a gap is taken. There always is one: at its own top the map cuts nothing.
    $n = $Centers.Count
    $perNode = ($null -ne $Above -and $null -ne $Below -and $Above.Count -eq $n -and $Below.Count -eq $n)
    $lo = New-Object 'double[]' $n; $hi = New-Object 'double[]' $n
    $isCut = $false
    for ($i = 0; $i -lt $n; $i++) {
        $up = $Half; $down = $Half
        if ($perNode) { $up = $Above[$i]; $down = $Below[$i] }
        $lo[$i] = - ($Centers[$i] + $down) * $Scale; $hi[$i] = - ($Centers[$i] - $up) * $Scale
        if ($Y -gt $lo[$i] -and $Y -lt $hi[$i]) { $isCut = $true }
    }
    if (-not $isCut) { return $Y }
    [Array]::Sort($lo, $hi)
    # The gaps, from the offset that moves the map up most to its own top: (from, to) pairs.
    $gaps = New-Object 'System.Collections.Generic.List[double]'
    $gaps.Add([double]::NegativeInfinity); $gaps.Add($lo[0])
    $end = $hi[0]
    for ($i = 1; $i -lt $n; $i++) {
        if ($lo[$i] -ge $end) { $gaps.Add($end); $gaps.Add($lo[$i]); $end = $hi[$i] }
        elseif ($hi[$i] -gt $end) { $end = $hi[$i] }
    }
    $gaps.Add($end); $gaps.Add([double]::PositiveInfinity)
    foreach ($keep in @($KeepTop, -1.0)) {
        $best = [double]::NaN; $bestMove = [double]::MaxValue
        for ($k = 0; $k -lt $gaps.Count; $k += 2) {
            $from = $gaps[$k]; $to = [math]::Min($gaps[$k + 1], $MaxY)
            if ($keep -ge 0) { $from = [math]::Max($from, - $keep * $Scale) }
            if ([double]::IsNegativeInfinity($from)) { $first = [double]::NegativeInfinity } else { $first = [math]::Ceiling($from) }
            $last = [math]::Floor($to)
            if ($first -gt $last) { continue }
            # Down (the cut node becomes whole): up to -Margin px of air above it, when the gap has them. Up (the cut node leaves
            # the view): the gap's own end, where the node above is just out of view and the next one has all the gap's air.
            $cand = $(if ($Y -lt $first) { [math]::Min($last, $first + $Margin) } else { $last })
            $move = [math]::Abs($cand - $Y)
            if ($move -lt $bestMove) { $best = $cand; $bestMove = $move }
        }
        if (-not [double]::IsNaN($best)) { return [double]$best }
        if ($keep -lt 0) { break }
    }
    return $Y
}

function Get-MspkiGuiMapNodeReach {
    <#
    .SYNOPSIS
    GUI-9 (C3B-03): how far a drawn map node reaches above and below its centre, in canvas units: the label box starts 18 above
    and is -LabelHeight high (two lines of text: 34); a status badge (problem, warning, needs rights) starts 23 above. One unit of
    air is added on both sides. Returns Above and Below. Pure.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Node, [double]$LabelHeight = 34)
    $above = 19.0
    if ($null -ne $Node -and [string]$Node.Tone -in @('Bad', 'Warn', 'Admin')) { $above = 24.0 }
    return [pscustomobject]@{ Above = $above; Below = [math]::Max(14.0, $LabelHeight - 18.0) + 1.0 }
}

function Get-MspkiGuiMapOpenX {
    <#
    .SYNOPSIS
    GUI-9 (C3B-03): where (px, the map's horizontal offset) a full-page map opens at a scale. A map that fits the view with its
    margins is centred, as before. A map that is a little too wide for that, but whose objects (from the first icon, 18 units in,
    to the end of the last label, 5 units before the canvas ends) still fit the view, is centred on its objects, so no label is
    cut by the right edge. Only a map whose objects are wider than the view opens at its left edge (16 px), as before. Pure.
    #>
    [CmdletBinding()]
    param([double]$ContentWidth, [double]$Scale = 1.0, [double]$ViewWidth = 0, [double]$Margin = 16, [double]$Left = 18, [double]$Right = 5, [double]$Air = 4)
    if ($ContentWidth -le 0 -or $Scale -le 0 -or $ViewWidth -le 0) { return $Margin }
    $x = ($ViewWidth - $ContentWidth * $Scale) / 2.0
    if ($x -ge $Margin) { return [double]$x }
    $objects = ($ContentWidth - $Left - $Right) * $Scale
    if ($objects -le ($ViewWidth - 2 * $Air)) { return [double][math]::Floor(($ViewWidth - $objects) / 2.0 - $Left * $Scale) }
    return [double]$Margin
}

function Get-MspkiGuiMiniMapCorner {
    <#
    .SYNOPSIS
    GUI-8 (V2-09): the corner of the map's view where the minimap covers no object: its icon or its label. -Rects: one row of four
    numbers per object, in the view's own coordinates (left, top, right, bottom), as a flat array. Corners are tried in the order
    bottom right (where it always was), bottom left, top left, top right. Returns the corner's name, or '' when every corner would
    cover an object. Pure.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([double]$ViewWidth, [double]$ViewHeight, [AllowEmptyCollection()][double[]]$Rects = @(), [double]$Width = 186, [double]$Height = 126, [double]$Margin = 12, [double]$Gap = 6)
    if ($ViewWidth -le 0 -or $ViewHeight -le 0) { return '' }
    $n = 0; if ($null -ne $Rects) { $n = [int][math]::Floor($Rects.Count / 4) }
    foreach ($corner in 'BottomRight', 'BottomLeft', 'TopLeft', 'TopRight') {
        $l = $(if ($corner -like '*Left') { $Margin } else { $ViewWidth - $Margin - $Width }); $t = $(if ($corner -like 'Top*') { $Margin } else { $ViewHeight - $Margin - $Height })
        $l -= $Gap; $t -= $Gap; $r = $l + $Width + 2 * $Gap; $b = $t + $Height + 2 * $Gap
        $free = $true
        for ($i = 0; $i -lt $n; $i++) {
            $k = $i * 4
            if ($Rects[$k] -lt $r -and $Rects[$k + 2] -gt $l -and $Rects[$k + 1] -lt $b -and $Rects[$k + 3] -gt $t) { $free = $false; break }
        }
        if ($free) { return $corner }
    }
    return ''
}

function Step-MspkiGuiMapZoom {
    # The next zoom stop in (or out) from the current zoom.
    param([double]$Scale, [ValidateSet('In', 'Out')][string]$Direction)
    $stops = $script:MspkiGuiMapZoomStops
    if ($Direction -eq 'In') { foreach ($s in $stops) { if ($s -gt $Scale + 0.001) { return $s } }; return $stops[-1] }
    for ($i = $stops.Count - 1; $i -ge 0; $i--) { if ($stops[$i] -lt $Scale - 0.001) { return $stops[$i] } }
    return $stops[0]
}

function Get-MspkiGuiMapZoomAt {
    <#
    .SYNOPSIS
    New offset for a zoom change that keeps the map point under (-PointX, -PointY) of the view where it is (zoom toward the mouse).
    #>
    [CmdletBinding()]
    param([double]$Scale, [double]$NewScale, [double]$OffsetX, [double]$OffsetY, [double]$PointX, [double]$PointY)
    $r = $NewScale / [math]::Max(0.0001, $Scale)
    return [pscustomobject]@{ X = $PointX - ($PointX - $OffsetX) * $r; Y = $PointY - ($PointY - $OffsetY) * $r }
}

function Get-MspkiGuiMapWhereText {
    # "Where this exists" for a node's hover card: up to four places the object was seen, named or expected and missing.
    param([Parameter(Mandatory = $true)]$Index, [AllowEmptyString()][string]$EntityId)
    if (-not $EntityId -or -not $Index.Obs.ContainsKey($EntityId)) { return '' }
    $rows = New-Object System.Collections.Generic.List[string]
    $obs = @($Index.Obs[$EntityId])
    foreach ($o in $obs) {
        if ($rows.Count -ge 4) { break }
        $k = switch ([string]$o.Kind) { 'Seen' { 'Seen in' } 'Referenced' { 'Named in' } default { 'Missing from' } }
        $loc = Format-MspkiGuiTextTimes -Text ([string]$o.Location)
        if ($loc.Length -gt 70) { $loc = $loc.Substring(0, 67) + '...' }
        $rows.Add(('{0} {1}: {2}' -f $k, [string]$o.Source, $loc))
    }
    if ($rows.Count -eq 0) { return '' }
    $t = 'Where this exists' + [Environment]::NewLine + ($rows -join [Environment]::NewLine)
    if ($obs.Count -gt 4) { $t += [Environment]::NewLine + ('and {0} more (open it for every place)' -f ($obs.Count - 4)) }
    return $t
}

function Invoke-MspkiGuiMapJob {
    <#
    .SYNOPSIS
    One map computation, the same in the window's background worker and inline: builds the base model once per results generation
    (kept in -Cache), then the view (filters, focus, groups, search) and its layout: -Request.Kind Page = natural width for zoom and pan,
    Overview = fitted to -Request.Width, with the build timeline. Returns the laid-out view, the base model and the time it took.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Request, [AllowNull()]$Index, [hashtable]$Status = @{}, [Parameter(Mandatory = $true)][hashtable]$Cache)
    # The Timeline page's rows (GX7) are computed by the same worker (GuiLifecycle.ps1).
    if ($Request.Kind -eq 'Timeline') { return (Invoke-MspkiGuiTimelineJob -Request $Request -Index $Index -Status $Status -Cache $Cache) }
    # The History page (GX8): reading earlier runs needs the module's JSON reader; the worker imports it the first time.
    if ($Request.Kind -in @('History', 'HistoryCompare')) {
        if (-not (Get-Command -Name ConvertFrom-MspkiResultsDocument -ErrorAction SilentlyContinue) -and $global:MspkiModulePath) { Import-Module -Name $global:MspkiModulePath -ErrorAction Stop }
        return (Invoke-MspkiGuiHistoryJob -Request $Request -Cache $Cache)
    }
    # Opening an earlier run (AUDIT-5 A5-13): the file is read, parsed and adapted here, off the window's thread.
    if ($Request.Kind -eq 'Open') {
        $o = $Request.Options
        try {
            if (-not (Get-Command -Name ConvertFrom-MspkiResultsDocument -ErrorAction SilentlyContinue) -and $global:MspkiModulePath) { Import-Module -Name $global:MspkiModulePath -ErrorAction Stop }
            $fi = [System.IO.FileInfo]::new([System.IO.Path]::GetFullPath([string]$o.Path))
            $d = Read-MspkiGuiResults -Path ([string]$o.Path)
            # LAB-9 (L8-28): the line History shows of this file is kept, so its first look does not read the file a second time.
            try { if (-not $Cache.ContainsKey('HistSum')) { $Cache.HistSum = @{} }; $Cache.HistSum[('{0}|{1}|{2}' -f $fi.FullName, $fi.Length, $fi.LastWriteTimeUtc.Ticks)] = Get-MspkiGuiRunSummary -Path $fi.FullName -Data $d } catch { $null = $_ }
            return [pscustomobject]@{ Kind = 'Open'; Gen = $Request.Gen; Seq = $o.Seq; Path = [string]$o.Path; Data = $d; Error = ''; Inner = ''; InvalidData = $false }
        }
        catch {
            $ex = $_.Exception
            return [pscustomobject]@{ Kind = 'Open'; Gen = $Request.Gen; Seq = $o.Seq; Path = [string]$o.Path; Data = $null; Error = [string]$ex.Message
                Inner = $(if ($null -ne $ex.InnerException) { [string]$ex.InnerException.Message } else { '' }); InvalidData = ($ex -is [System.IO.InvalidDataException]) }
        }
    }
    # The "CAs and templates" page (GUI-1): the hierarchy and the matrix of a run, and the issued-certificate rows (GuiPki.ps1). The hierarchy
    # of a results file written before it was stored is rebuilt with the engine's own model function: the worker imports the module then.
    if ($Request.Kind -in @('Pki', 'Issued', 'IssuedView')) {
        if ($Request.Kind -eq 'Pki' -and -not (Get-Command -Name Get-MspkiCaHierarchy -ErrorAction SilentlyContinue) -and $global:MspkiModulePath) {
            $inv = $Request.Options.Inventory
            if ($null -ne $inv -and ($null -eq $inv.PSObject.Properties['Hierarchy'] -or $null -eq $inv.Hierarchy)) { Import-Module -Name $global:MspkiModulePath -ErrorAction Stop }
        }
        return (Invoke-MspkiGuiPkiJob -Request $Request -Cache $Cache)
    }
    # MIG-GUI: the planner (GuiMigration.ps1): the servers of a run, a plan and its view, an import, a comparison, the export. The engine's
    # own functions do the work; the function imports the module itself and never throws.
    if ([string]$Request.Kind -like 'Mig*') { return (Invoke-MspkiGuiMigrationJob -Request $Request) }
    # FIX-5 B5: the heavy, pure part of the Findings, discovery tree and Objects pages after a deferred show (GuiView.ps1).
    if ($Request.Kind -eq 'Stage') {
        # FIX-3B (C3B-20): the Overview needs the engine too (Get-MspkiRunCoverage), and it is the first job of a window. Without the module the
        # job failed here and the window worked the whole Overview out again on its own thread (about 1.5 s of a 1.9 s hold).
        if ($Request.Options.Stage -in @('Overview', 'Tree') -and -not (Get-Command -Name Get-MspkiDiscoveryTree -ErrorAction SilentlyContinue) -and $global:MspkiModulePath) { Import-Module -Name $global:MspkiModulePath -ErrorAction Stop }
        return (Invoke-MspkiGuiStageJob -Request $Request)
    }
    # D39 (FIX-12, V2-01): the read-only report of results opened from a file, built fresh by the engine's report writer (GuiModel.ps1).
    if ($Request.Kind -eq 'Report') {
        $o = $Request.Options
        try { return [pscustomobject]@{ Kind = 'Report'; Gen = $Request.Gen; Data = $o.Data; Path = (New-MspkiGuiReadOnlyReport -Data $o.Data -OutputRoot ([string]$o.OutputRoot)); Error = '' } }
        catch { return [pscustomobject]@{ Kind = 'Report'; Gen = $Request.Gen; Data = $o.Data; Path = ''; Error = [string]$_.Exception.Message } }
    }
    # "Copy fix script" (GUI-2): what each finding offers, from the catalog. The catalog is the engine's data: the worker imports the module.
    if ($Request.Kind -eq 'Fix') {
        if (-not (Get-Command -Name Get-MspkiFixScriptState -ErrorAction SilentlyContinue) -and $global:MspkiModulePath) { Import-Module -Name $global:MspkiModulePath -ErrorAction Stop }
        return (Invoke-MspkiGuiFixJob -Request $Request)
    }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    if (-not $Cache.ContainsKey('Gen') -or $Cache.Gen -ne $Request.Gen) {
        $Cache.Base = $null
        if ($null -ne $Index) { $Cache.Base = Get-MspkiGuiMapModel -Index $Index -FindingStatus $Status }
        $Cache.Gen = $Request.Gen
        if ($null -ne $Cache.Base -and $null -ne $Index) { foreach ($n in $Cache.Base.Nodes) { $n | Add-Member -NotePropertyName WhereText -NotePropertyValue (Get-MspkiGuiMapWhereText -Index $Index -EntityId ([string]$n.EntityId)) -Force } }
    }
    $modelMs = $sw.ElapsedMilliseconds
    $b = $Cache.Base
    if ($null -eq $b -or @($b.Nodes).Count -eq 0) { return [pscustomobject]@{ Kind = $Request.Kind; Gen = $Request.Gen; Empty = $true; View = $null; Base = $b; ModelMs = $modelMs; LayoutMs = 0 } }
    $o = $(if ($Request.ContainsKey('Options') -and $null -ne $Request.Options) { $Request.Options } else { @{} })
    $p = @{ Model = $b }
    foreach ($k in 'Status', 'Type', 'FocusId', 'Expanded', 'Threshold', 'Search') { if ($o.ContainsKey($k) -and $null -ne $o[$k]) { $p[$k] = $o[$k] } }
    if ($o.ContainsKey('OnlyProblems') -and $o.OnlyProblems) { $p.OnlyProblems = $true }
    $sw.Restart()
    $v = Get-MspkiGuiMapView @p
    if (@($v.Nodes).Count -gt 0) {
        if ($Request.Kind -eq 'Page') { $fill = 0.0; if ($o.ContainsKey('ViewWidth') -and $o.ViewWidth) { $fill = [double]$o.ViewWidth }; [void](Set-MspkiGuiMapLayout -Model $v -Natural -LabelWidth 240 -Gap 46 -FillWidth $fill -FloorScale $script:MspkiGuiMapFloorScale) }
        else { [void](Set-MspkiGuiMapLayout -Model $v -Width ([double]$Request.Width) -LabelWidth 190) }
        $v | Add-Member -NotePropertyName TotalMs -NotePropertyValue (Set-MspkiGuiMapTimeline -Model $v) -Force
    }
    return [pscustomobject]@{ Kind = $Request.Kind; Gen = $Request.Gen; Empty = $false; View = $v; Base = $b; ModelMs = $modelMs; LayoutMs = $sw.ElapsedMilliseconds }
}

function Test-MspkiGuiMapRelayout {
    <#
    .SYNOPSIS
    GUI-2 (A5-31): whether the full-page map should be laid out again because the view's width changed since its last layout: by more
    than 120 px (a smaller change is not worth moving every node). Pure.
    #>
    [CmdletBinding()]
    param([double]$LaidOutFor = 0, [double]$ViewWidth = 0,
        # GUI-9 (C3B-03): the width of the map as it was laid out and the scale it opens at. A view that got narrower by less than
        # 120 px is laid out again all the same when it held the map's objects before and does not hold them now (the last
        # column's labels can then be shortened, Set-MspkiGuiMapLayout -FloorScale).
        [double]$ContentWidth = 0, [double]$Scale = 0)
    if ($ViewWidth -le 0) { return $false }
    if ([math]::Abs($ViewWidth - $LaidOutFor) -gt 120) { return $true }
    if ($ContentWidth -gt 0 -and $Scale -gt 0 -and $ViewWidth -lt $LaidOutFor) {
        $objects = ($ContentWidth - 23) * $Scale
        return ($objects -le ($LaidOutFor + 32 - 8) -and $objects -gt ($ViewWidth + 32 - 8))
    }
    return $false
}

function Get-MspkiGuiMapCardPlan {
    <#
    .SYNOPSIS
    FINISH-1 B2 (AUDIT-6A A6A-03; replaces the GUI-2 rule "a node cut by the top edge is not drawn, its links still are"): what the
    Overview map card shows of a map that is larger than the card. A subset in which every link ends at two nodes on show. Pure.

    .DESCRIPTION
    A node is on the card when all of it (20 px above and below its centre: the circle, and a label of two lines) lies between the
    line under the captions and the strip of "Open the whole map". A link is on the card only when both of its ends are. A node that
    is not a CA and that lost every one of its links to the cut is left out too: alone on the card it would read as belonging to no CA.
    A CA stays (its issuer may be above the card), and so does an object that never had a link.
    Returns { Shown (id -> bool); Links (bool per link, in the order given); ShownCount; Total; Partial }.

    .PARAMETER Top
    Where the map starts on its canvas (the height of the captions): a node's centre on the canvas is its Y plus this.

    .PARAMETER Offset
    How far the card scrolled the map (Get-MspkiGuiMapCardOffset). 0: nothing is above the card.

    .PARAMETER BottomReserve
    The height of the strip of "Open the whole map" when it is on show (0 when the map ends inside the card).
    #>
    [CmdletBinding()]
    param(
        [AllowNull()][AllowEmptyCollection()][object[]]$Nodes = @(), [AllowNull()][AllowEmptyCollection()][object[]]$Links = @(),
        [double]$Top = 28, [double]$Offset = 0, [double]$ViewHeight = 560, [double]$HeaderHeight = 28, [double]$BottomReserve = 0, [double]$Half = 20
    )
    $edge = $Offset + $HeaderHeight
    $bottom = $Offset + $ViewHeight - $BottomReserve
    $shown = @{}; $kind = @{}
    foreach ($n in @($Nodes)) {
        if ($null -eq $n) { continue }
        $y = [double]$n.Y + $Top
        $ok = $true
        if ($Offset -gt 0 -and ($y - $Half) -lt ($edge + 2)) { $ok = $false }
        if ($BottomReserve -gt 0 -and ($y + $Half) -gt $bottom) { $ok = $false }
        $shown[[string]$n.Id] = $ok; $kind[[string]$n.Id] = [string]$n.Kind
    }
    # Links of each node: all of them, and those with both ends on the card.
    $all = @{}; $kept = @{}
    foreach ($l in @($Links)) {
        if ($null -eq $l) { continue }
        $f = [string]$l.From; $t = [string]$l.To
        $both = ($shown.ContainsKey($f) -and $shown[$f] -and $shown.ContainsKey($t) -and $shown[$t])
        foreach ($id in @($f, $t)) { $all[$id] = 1 + [int]$all[$id]; if ($both) { $kept[$id] = 1 + [int]$kept[$id] } }
    }
    foreach ($id in @($shown.Keys)) {
        if ($shown[$id] -and $kind[$id] -notin @('CA', 'Unknown') -and [int]$all[$id] -gt 0 -and [int]$kept[$id] -eq 0) { $shown[$id] = $false }
    }
    $linkShown = New-Object 'System.Collections.Generic.List[bool]'
    foreach ($l in @($Links)) {
        if ($null -eq $l) { $linkShown.Add($false); continue }
        $f = [string]$l.From; $t = [string]$l.To
        $linkShown.Add(($shown.ContainsKey($f) -and $shown[$f] -and $shown.ContainsKey($t) -and $shown[$t]))
    }
    $count = @($shown.Keys | Where-Object { $shown[$_] }).Count
    return [pscustomobject]@{ Shown = $shown; Links = $linkShown.ToArray(); ShownCount = [int]$count; Total = [int]$shown.Count; Partial = ($count -lt $shown.Count) }
}

function Get-MspkiGuiMapCardMoreText {
    # The words of the card's button: how much of the map is on the card (-Total counts the objects of the map, grouped ones too).
    [CmdletBinding()]
    param([int]$Shown = 0, [int]$Total = 0)
    if ($Shown -lt $Total) { return ('Open the whole map ({0} of {1} objects are on this card)' -f $Shown, $Total) }
    return ('Open the whole map ({0})' -f $(if ($Total -eq 1) { '1 object' } else { '{0} objects' -f $Total }))
}

function Get-MspkiGuiMapCardOffset {
    <#
    .SYNOPSIS
    D-09: how far (px) the Overview card scrolls a map that is taller than the card, so that it opens centred on the CA columns instead of
    on groups and a fan of links from nowhere. 0 when the map fits or has no CA. Never past the first CA, never past the bottom.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model, [double]$ViewHeight = 560, [double]$HeaderHeight = 28)
    $total = [double]$Model.Height + $HeaderHeight
    if ($total -le $ViewHeight) { return 0.0 }
    $ys = @(foreach ($n in @($Model.Nodes)) { if ([string]$n.Kind -in @('CA', 'Unknown')) { [double]$n.Y } })
    if ($ys.Count -eq 0) { return 0.0 }
    $min = ($ys | Measure-Object -Minimum).Minimum
    $max = ($ys | Measure-Object -Maximum).Maximum
    $off = ($min + $max) / 2 + $HeaderHeight - $ViewHeight / 2
    # AUDIT-6A A6A-03: the first CA stays whole under the captions (20 px above its centre, and the 2 px of Get-MspkiGuiMapCardPlan).
    # With 8 px it sat on the line and was hidden, and its links started from an empty point.
    $off = [math]::Min($off, $min - 24)
    $off = [math]::Min($off, $total - $ViewHeight)
    return [double][math]::Max(0, [math]::Floor($off))
}

function Get-MspkiGuiMapNodeOfEntity {
    <#
    .SYNOPSIS
    The id of the map object that stands for one object of the run (GUI-2 C4: a CA of the hierarchy opens on the map). Empty when the
    map does not hold it.
    #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][object[]]$Nodes = @(), [AllowEmptyString()][string]$EntityId = '')
    if (-not $EntityId) { return '' }
    foreach ($n in @($Nodes)) { if ($null -ne $n -and [string]$n.EntityId -eq $EntityId) { return [string]$n.Id } }
    return ''
}
