# CA hierarchy (GUI-1, SCENARIOS B2-01): every CA under the CA that signed it, one hierarchy per trust anchor. A pure function over the
# inventory: nothing is read or written here. The link is the certificate's authority key identifier (Confirmed); without one, the issuer
# name (not confirmed). A root that has a certificate in AD and no Enterprise CA object is an OFFLINE ROOT: it is expected to be switched
# off, so nothing here (or in the window) treats it as a CA that failed to answer.
# FINISH-1 B2 (AUDIT-6A A6A-05): that holds only for a root that a CA of this forest chains to. A self-signed certificate in AD with no
# CA under it (a partner's root, a public root, a new root before its first sub CA) is a PUBLISHED ROOT: the run knows that it is
# published and nothing else, so it is not called "offline" or "expected to be off" (rule 8: an inference is not shown as a fact).

$script:MspkiHierarchyKindText = @{
    EnterpriseRoot        = 'Enterprise root CA'
    EnterpriseSubordinate = 'Enterprise subordinate CA'
    EnterpriseCA          = 'Enterprise CA'
    OfflineRoot           = 'Offline root CA'
    PublishedRoot         = 'Root published in AD (no CA of this forest under it)'
    StandaloneSubordinate = 'Standalone subordinate CA'
    UnknownIssuer         = 'Issuer not found in this run'
}

function Get-MspkiCommonName {
    # The CN of a distinguished name ("CN=Example-Root-CA, DC=corp" -> "Example-Root-CA"); the whole text when it has none.
    param([AllowEmptyString()][string]$DistinguishedName)
    if ($DistinguishedName -match '(?i)^\s*CN\s*=\s*((?:\\.|[^,])+)') { return ($Matches[1] -replace '\\(.)', '$1').Trim() }
    return $DistinguishedName.Trim()
}

function Get-MspkiCaHierarchy {
    <#
    .SYNOPSIS
    Builds the CA hierarchies of a run: { SchemaVersion; Hierarchies[] { Root; RootKind; Offline; Nodes[] }; Counts }. Nodes are in
    depth-first order with Depth and ParentKey, so a reader can draw the tree without walking it again.
    .DESCRIPTION
    A node is one CA: an Enterprise CA (from Enrollment Services) or a CA known only by its certificate (an offline root, a standalone
    policy CA). Its facts come from its current certificate generation. Node fields: Key, Name, Subject, Kind, KindText, Enterprise,
    ExpectedOff, CAName, Config, Host, Depth, ParentKey, IssuerName, IssuerConfirmed, CertificateFound, Thumbprint, SubjectKeyId,
    NotBefore, NotAfter, DaysLeft, KeyText, Generations, Children.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory)
    $out = [pscustomobject][ordered]@{ SchemaVersion = 1; Hierarchies = @(); Counts = [pscustomobject][ordered]@{ Hierarchies = 0; CAs = 0; EnterpriseCAs = 0; OfflineRoots = 0; PublishedRoots = 0; UnknownIssuers = 0 } }
    if ($null -eq $Inventory) { return $out }
    $prop = { param($o, [string]$n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    $cas = @(@(& $prop $Inventory 'EnterpriseCAs') | Where-Object { $null -ne $_ -and [string]$_.Name })
    $certs = @(@(& $prop $Inventory 'CACertificates') | Where-Object { $null -ne $_ -and $null -ne (& $prop $_ 'Info') })
    $nodes = [ordered]@{}
    $caByName = @{}
    foreach ($ca in $cas) { $caByName[([string]$ca.Name).ToLowerInvariant()] = $ca }

    # One identity per CA: the Enterprise CA name, else the certificate subject.
    $groups = [ordered]@{}
    foreach ($c in $certs) {
        if ([bool](& $prop $c 'Leftover')) { continue }
        $caName = [string](& $prop $c 'CAName')
        $subject = [string]$c.Info.Subject
        if ($caName -and $caByName.ContainsKey($caName.ToLowerInvariant())) { $key = 'ca:' + $caName.ToLowerInvariant() }
        else {
            $role = [string](& $prop $c 'Role')
            if ($role -notmatch 'Root|Subordinate' -and -not [bool](& $prop $c.Info 'IsCA')) { continue }
            $key = 'dn:' + $subject.ToLowerInvariant()
            # A certificate of an Enterprise CA that discovery could not tie to its CA still belongs to it when the CN is the CA's name.
            $cn = (Get-MspkiCommonName -DistinguishedName $subject).ToLowerInvariant()
            if ($caByName.ContainsKey($cn) -and $role -like 'Enterprise*') { $key = 'ca:' + $cn }
        }
        if (-not $groups.Contains($key)) { $groups[$key] = New-Object System.Collections.ArrayList }
        [void]$groups[$key].Add($c)
    }
    foreach ($ca in $cas) { $k = 'ca:' + ([string]$ca.Name).ToLowerInvariant(); if (-not $groups.Contains($k)) { $groups[$k] = New-Object System.Collections.ArrayList } }

    $bySki = @{}; $bySubject = @{}
    foreach ($key in $groups.Keys) {
        $list = @($groups[$key])
        $current = $null
        foreach ($c in $list) {
            if ($null -eq $current) { $current = $c; continue }
            $a = ([string](& $prop $c 'Lifecycle') -eq 'Current'); $b = ([string](& $prop $current 'Lifecycle') -eq 'Current')
            if (($a -and -not $b) -or ($a -eq $b -and [string]$c.Info.NotAfter -gt [string]$current.Info.NotAfter)) { $current = $c }
        }
        $ca = $null
        if ($key.StartsWith('ca:')) { $ca = $caByName[$key.Substring(3)] }
        $role = ''; if ($null -ne $current) { $role = [string](& $prop $current 'Role') }
        # Self-issued: the flag the engine writes, or (a results file written before the flag existed) a subject that is its own issuer.
        $self = ($null -ne $current -and ([bool](& $prop $current.Info 'SelfIssued') -or ([string]$current.Info.Subject -and [string]$current.Info.Subject -eq [string]$current.Info.Issuer)))
        $kind = ''
        if ($null -ne $ca) {
            if ($role -in @('EnterpriseRoot', 'EnterpriseSubordinate')) { $kind = $role }
            else {
                $typeName = [string](& $prop (& $prop $ca 'Properties') 'CATypeName')
                if ($typeName -match 'Root') { $kind = 'EnterpriseRoot' } elseif ($typeName -match 'Subordinate') { $kind = 'EnterpriseSubordinate' }
                elseif ($null -ne $current) { $kind = $(if ($self) { 'EnterpriseRoot' } else { 'EnterpriseSubordinate' }) }
                else { $kind = 'EnterpriseCA' }
            }
        }
        elseif ($self) { $kind = 'OfflineRoot' }
        else { $kind = 'StandaloneSubordinate' }
        $name = $(if ($null -ne $ca) { [string]$ca.Name } else { Get-MspkiCommonName -DistinguishedName ([string]$current.Info.Subject) })
        $n = [ordered]@{
            Key = $key; Name = $name; Subject = ''; Kind = $kind; KindText = $script:MspkiHierarchyKindText[$kind]; Enterprise = ($null -ne $ca); ExpectedOff = ($kind -eq 'OfflineRoot')
            CAName = $(if ($null -ne $ca) { [string]$ca.Name } else { '' }); Config = [string](& $prop $ca 'Config'); Host = [string](& $prop $ca 'DnsHostName')
            Depth = 0; ParentKey = ''; IssuerName = ''; IssuerConfirmed = $false; CertificateFound = ($null -ne $current)
            Thumbprint = ''; SubjectKeyId = ''; AuthorityKeyId = ''; SelfIssued = $self; NotBefore = ''; NotAfter = ''; DaysLeft = $null; KeyText = ''; Generations = $list.Count; Children = 0; Reason = ''
        }
        if ($null -ne $current) {
            $i = $current.Info
            $n.Subject = [string]$i.Subject; $n.Thumbprint = [string](& $prop $current 'Thumbprint'); $n.SubjectKeyId = [string](& $prop $i 'SubjectKeyId'); $n.AuthorityKeyId = [string](& $prop $i 'AuthorityKeyId')
            $n.NotBefore = [string](& $prop $i 'NotBefore'); $n.NotAfter = [string](& $prop $i 'NotAfter')
            $d = & $prop $i 'DaysLeft'; if ($null -ne $d -and '' -ne [string]$d) { $n.DaysLeft = [int][math]::Floor([double]$d) }
            $kTxt = [string](& $prop $i 'KeyText'); if (-not $kTxt) { $kSz = [string](& $prop $i 'KeySize'); $kTxt = $(if ($kSz -and $kSz -ne '0') { ('{0} {1}' -f [string](& $prop $i 'KeyAlgorithm'), $kSz).Trim() } else { [string](& $prop $i 'KeyAlgorithm') }) }
            $kt = @(@($kTxt, [string](& $prop $i 'SignatureAlgorithm')) | Where-Object { $_ })
            $n.KeyText = $kt -join ', '
            if (-not $self) { $n.IssuerName = Get-MspkiCommonName -DistinguishedName ([string]$i.Issuer) }
            # Every generation's key can be the parent of a CA below (a child signed before a renewal names the older key).
            foreach ($c in $list) { $s = [string](& $prop $c.Info 'SubjectKeyId'); if ($s) { $bySki[$s.ToUpperInvariant()] = $key } }
            $bySubject[([string]$i.Subject).ToLowerInvariant()] = $key
        }
        $nodes[$key] = $n

        $n['_current'] = $current
    }

    # Parents: by key identifier (confirmed), else by issuer name, else by the parent the CA's own properties name; else "issuer not found".
    foreach ($key in @($nodes.Keys)) {
        $n = $nodes[$key]
        $current = $n['_current']
        if ($n.SelfIssued) { continue }
        $parent = ''; $confirmed = $false
        if ($null -ne $current) {
            $aki = $n.AuthorityKeyId
            if ($aki -and $bySki.ContainsKey($aki.ToUpperInvariant()) -and $bySki[$aki.ToUpperInvariant()] -ne $key) { $parent = $bySki[$aki.ToUpperInvariant()]; $confirmed = $true }
            elseif (-not $aki) { $is = ([string]$current.Info.Issuer).ToLowerInvariant(); if ($bySubject.ContainsKey($is) -and $bySubject[$is] -ne $key) { $parent = $bySubject[$is] } }
        }
        if (-not $parent -and $n.Enterprise) {
            $pc = [string](& $prop (& $prop $caByName[$key.Substring(3)] 'Properties') 'ParentCA')
            if ($pc) {
                $pn = ($pc -split '\\')[-1].ToLowerInvariant()
                if ($nodes.Contains('ca:' + $pn) -and ('ca:' + $pn) -ne $key) { $parent = 'ca:' + $pn; if (-not $n.IssuerName) { $n.IssuerName = [string]$nodes[$parent].Name } }
            }
        }
        if (-not $parent) {
            if ($n.Kind -eq 'EnterpriseRoot') { continue }
            $issuerName = $(if ($n.IssuerName) { $n.IssuerName } else { '' })
            $uk = 'unknown:' + $(if ($issuerName) { $issuerName.ToLowerInvariant() } else { $key })
            if (-not $nodes.Contains($uk)) {
                $nodes[$uk] = [ordered]@{
                    Key = $uk; Name = $(if ($issuerName) { $issuerName } else { 'Issuer not known' }); Subject = $(if ($null -ne $current) { [string]$current.Info.Issuer } else { '' }); Kind = 'UnknownIssuer'
                    KindText = $(if ($null -eq $current) { 'Issuer not known: the certificate of the CA below was not read' } else { $script:MspkiHierarchyKindText['UnknownIssuer'] }); Enterprise = $false; ExpectedOff = $false; CAName = ''; Config = ''; Host = ''; Depth = 0; ParentKey = ''; IssuerName = ''
                    IssuerConfirmed = $false; CertificateFound = $false; Thumbprint = ''; SubjectKeyId = ''; AuthorityKeyId = ''; SelfIssued = $true; NotBefore = ''; NotAfter = ''; DaysLeft = $null
                    KeyText = ''; Generations = 0; Children = 0; _current = $null
                    # Why there is no issuer: the CA's own certificate was not read (so nobody knows who signed it), or it was read
                    # and names an issuer whose certificate is not in the run.
                    Reason = $(if ($null -eq $current) { 'CertificateNotRead' } else { 'IssuerNotFound' })
                }
            }
            $parent = $uk
        }
        $n.ParentKey = $parent; $n.IssuerConfirmed = $confirmed
        if (-not $n.IssuerName) { $n.IssuerName = [string]$nodes[$parent].Name }
    }

    # Depth-first order from each root; a loop (cross-certificates) is cut where it would repeat.
    $kids = @{}
    foreach ($key in $nodes.Keys) { $p = [string]$nodes[$key].ParentKey; if ($p) { if (-not $kids.ContainsKey($p)) { $kids[$p] = New-Object System.Collections.ArrayList }; [void]$kids[$p].Add($key) } }
    $byName = { param($keys) @($keys | Sort-Object { [string]$nodes[$_].Name }, { $_ }) }
    $roots = @(& $byName @($nodes.Keys | Where-Object { -not [string]$nodes[$_].ParentKey }))
    # Hierarchies that hold an Enterprise CA first, then the others (a trusted root that signed nothing here), each group by root name.
    $list = New-Object System.Collections.ArrayList
    foreach ($r in $roots) {
        $seen = @{}; $ordered = New-Object System.Collections.ArrayList
        $stack = New-Object System.Collections.Stack
        $stack.Push(@($r, 0))
        while ($stack.Count -gt 0) {
            $item = $stack.Pop(); $k = [string]$item[0]
            if ($seen.ContainsKey($k)) { continue }
            $seen[$k] = $true
            $n = $nodes[$k]; $n.Depth = [int]$item[1]
            $children = @(); if ($kids.ContainsKey($k)) { $children = @(& $byName @($kids[$k])) }
            $n.Children = $children.Count
            [void]$ordered.Add($n)
            for ($i = $children.Count - 1; $i -ge 0; $i--) { $stack.Push(@($children[$i], ([int]$item[1] + 1))) }
        }
        $rootNode = $nodes[$r]
        # A6A-05: "offline root" only when a CA found in this run chains to it.
        if ([string]$rootNode.Kind -eq 'OfflineRoot' -and [int]$rootNode.Children -eq 0) {
            $rootNode.Kind = 'PublishedRoot'; $rootNode.KindText = $script:MspkiHierarchyKindText['PublishedRoot']; $rootNode.ExpectedOff = $false
        }
        $objs = @($ordered | ForEach-Object { $c = [ordered]@{}; foreach ($p in $_.Keys) { if ($p -ne '_current' -and $p -ne 'AuthorityKeyId' -and $p -ne 'SelfIssued') { $c[$p] = $_[$p] } }; [pscustomobject]$c })
        [void]$list.Add([pscustomobject][ordered]@{
            Root = [string]$rootNode.Name; RootKind = [string]$rootNode.Kind; Offline = [bool]$rootNode.ExpectedOff
            EnterpriseCAs = @($objs | Where-Object { $_.Enterprise }).Count; Nodes = $objs
        })
    }
    $sorted = @($list | Sort-Object @{ Expression = { if ($_.EnterpriseCAs -gt 0) { 0 } else { 1 } } }, @{ Expression = { $_.Root } })
    $out.Hierarchies = $sorted
    $all = @($sorted | ForEach-Object { $_.Nodes })
    $out.Counts.Hierarchies = $sorted.Count
    $out.Counts.UnknownIssuers = @($all | Where-Object { $_.Kind -eq 'UnknownIssuer' }).Count
    $out.Counts.CAs = $all.Count - $out.Counts.UnknownIssuers
    $out.Counts.EnterpriseCAs = @($all | Where-Object { $_.Enterprise }).Count
    $out.Counts.OfflineRoots = @($all | Where-Object { $_.Kind -eq 'OfflineRoot' }).Count
    $out.Counts.PublishedRoots = @($all | Where-Object { $_.Kind -eq 'PublishedRoot' }).Count
    return $out
}
