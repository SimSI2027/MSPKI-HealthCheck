# Confirmed causes (docs/FIX-MODE.md section 12; owner decisions D23 and D25). A fix script is offered only for a cause that the run's
# own evidence confirmed. This file holds the three parts of that rule that must be hard to get wrong:
#   - the cause registry (src/Knowledge/FixCauses.psd1, data only);
#   - Add-MspkiConfirmedCause, the ONLY way a finding gets a confirmed cause: called where the engine reads the fact, with the evidence
#     sentence; never derived from a status code, a topic, a message or a diagnosis rank;
#   - Get-MspkiCaRetirementProof, the ONLY way to prove that a CA (or an earlier installation of it) is retired: independent positive
#     facts must agree, and "this computer could not resolve or reach it" is never one of them. Only such a proof can stamp a cause of
#     class Retirement, and only a Retirement cause can unlock a removal script.
# Nothing here contacts anything or changes anything: the facts are handed in by the caller.

$script:MspkiFixCauses = $null
# Proofs issued in this session, by token: a proof object that did not come from Get-MspkiCaRetirementProof is refused.
$script:MspkiRetirementProofs = @{}

function Get-MspkiFixCause {
    <#
    .SYNOPSIS
    The cause registry: every cause a fix script may repair (src/Knowledge/FixCauses.psd1), as a hashtable by id, or one cause by its
    id ($null when the registry does not hold it). Each: Statement, Evidence, Class (Repair or Retirement), Confirmable ($false when the
    engine cannot confirm it yet: docs/ROADMAP.md lists the evidence it would need).

    .PARAMETER Id
    One cause id. Without it the whole registry is returned.

    .PARAMETER Path
    A data file to read instead of the product's own (tests use this).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Id = '', [string]$Path = '')
    $data = $script:MspkiFixCauses
    if ($Path -or $null -eq $data) {
        $file = $(if ($Path) { $Path } else { Join-Path $script:MspkiKnowledgeRoot 'FixCauses.psd1' })
        $data = @{}
        try { $read = (Import-PowerShellDataFile -LiteralPath $file).Causes; if ($read -is [hashtable]) { $data = $read } } catch { $data = @{} }
        if (-not $Path) { $script:MspkiFixCauses = $data }
    }
    if ($Id) { if ($data.ContainsKey($Id) -and $data[$Id] -is [hashtable]) { return $data[$Id] }; return $null }
    return $data
}

function Get-MspkiCaRetirementProof {
    <#
    .SYNOPSIS
    The proof that a CA, or an earlier installation of a CA, is retired (owner decision D25; AUDIT-6B ruling B4-16). Pure: it judges the
    facts it is given and contacts nothing. Returns { Kind; Cause; Subject; HostName; Proven; Facts; NotProvenWhy; Evidence; Token }.

    .DESCRIPTION
    HostRetired (cause ca-host-retired): Proven only when BOTH hold: the DNS servers of the CA host's own domain were asked directly
    and every one that answered said the name does not exist (Dns.State 'NoSuchName'); and the directory was searched and holds no
    computer account with that DNS host name (Directory.State 'NoAccount'). A failed lookup on this computer, a timeout, a refused
    connection, a query or a search that was not made, or one sign without the other, is never proof.
    InstallationRetired (cause ca-installation-retired): Proven only when the CA of that name answered in this run, its own list of CA
    certificates does not hold the certificate, and no AIA object carries it.

    .PARAMETER Dns
    { State = NoSuchName | Resolves | Mixed | NoAnswer | NotAsked; Servers; Detail }: the answer of the domain's own DNS servers.

    .PARAMETER Directory
    { State = NoAccount | AccountExists | NotSearched; Detail }: the search for the host's computer account.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][ValidateSet('HostRetired', 'InstallationRetired')][string]$Kind,
        [Parameter(Mandatory = $true)][string]$Subject,
        [string]$HostName = '',
        [AllowNull()]$Dns = $null,
        [AllowNull()]$Directory = $null,
        # CHECK-5 C5-04: the newest CRL of the CA in this run, when its next one is not overdue yet (a text that names it); '' = none.
        [string]$CurrentCrl = '',
        [bool]$CaAnswered = $false,
        [bool]$CaListsCertificate = $true,
        [bool]$InAia = $true,
        [string]$Thumbprint = ''
    )
    $facts = New-Object System.Collections.ArrayList
    $why = New-Object System.Collections.ArrayList
    $evidence = ''
    $cause = ''
    if ($Kind -eq 'HostRetired') {
        $cause = 'ca-host-retired'
        $ds = ''; $dd = ''
        if ($null -ne $Dns) { $ds = [string]$Dns.State; $dd = [string]$Dns.Detail }
        $as = ''; $ad = ''
        if ($null -ne $Directory) { $as = [string]$Directory.State; $ad = [string]$Directory.Detail }
        [void]$facts.Add(('DNS of the domain, asked directly: {0}' -f $(if ($dd) { $dd } elseif ($ds) { $ds } else { 'not asked' })))
        [void]$facts.Add(('Computer account in the directory: {0}' -f $(if ($ad) { $ad } elseif ($as) { $as } else { 'not searched' })))
        if (-not $HostName) { [void]$why.Add('the CA object names no host') }
        switch ($ds) {
            'NoSuchName' { }
            'Resolves' { [void]$why.Add('the domain''s own DNS servers resolve the host name') }
            'Mixed' { [void]$why.Add('the domain''s DNS servers do not agree about the host name') }
            'NoAnswer' { [void]$why.Add('no DNS server of the domain answered the direct question') }
            default { [void]$why.Add('the domain''s DNS servers were not asked directly') }
        }
        switch ($as) {
            'NoAccount' { }
            'AccountExists' { [void]$why.Add('the directory still holds a computer account for the host') }
            default { [void]$why.Add('the directory could not be searched for the host''s computer account') }
        }
        # A CA can move to another server with its name and key. While its newest CRL is not overdue, nothing shows that it stopped.
        [void]$facts.Add(('Sign of life of the CA itself: {0}' -f $(if ($CurrentCrl) { $CurrentCrl } else { 'none (this run found no CRL of it whose next one is not overdue)' })))
        if ($CurrentCrl) { [void]$why.Add('its newest CRL is not overdue yet, so the CA may work on another server') }
        $evidence = ('The DNS servers of the domain, asked directly, say that {0} does not exist, and the directory holds no computer account with that DNS host name. This run found no CRL of the CA whose next one is not overdue.' -f $HostName)
    }
    else {
        $cause = 'ca-installation-retired'
        [void]$facts.Add(('The CA {0} answered in this run: {1}' -f $Subject, $(if ($CaAnswered) { 'yes' } else { 'no' })))
        [void]$facts.Add(('The CA''s own list of CA certificates holds {0}: {1}' -f $(if ($Thumbprint) { $Thumbprint } else { 'the certificate' }), $(if ($CaListsCertificate) { 'yes, or not known' } else { 'no' })))
        [void]$facts.Add(('An AIA object carries the certificate: {0}' -f $(if ($InAia) { 'yes, or not known' } else { 'no' })))
        if (-not $CaAnswered) { [void]$why.Add('the CA did not answer in this run, so its own list of certificates is not known') }
        if ($CaListsCertificate) { [void]$why.Add('the CA lists the certificate, or its list was not read') }
        if ($InAia) { [void]$why.Add('an AIA object still carries the certificate, or the AIA container was not read') }
        $evidence = ('The CA {0} answered in this run, its own list of CA certificates does not hold the certificate{1}, and no AIA object carries it.' -f $Subject, $(if ($Thumbprint) { ' ' + $Thumbprint } else { '' }))
    }
    $proven = ($why.Count -eq 0)
    $proof = [pscustomobject][ordered]@{
        PSTypeName   = 'Mspki.RetirementProof'
        Kind         = $Kind
        Cause        = $cause
        Subject      = $Subject
        HostName     = $HostName
        Proven       = $proven
        Facts        = [string[]]$facts.ToArray()
        NotProvenWhy = $(if ($proven) { '' } else { ($why -join '; ') })
        Evidence     = $(if ($proven) { $evidence } else { '' })
        Token        = [guid]::NewGuid().ToString('N')
    }
    if ($proven) { $script:MspkiRetirementProofs[$proof.Token] = $proof }
    return $proof
}

function Remove-MspkiConfirmedCause {
    <#
    .SYNOPSIS
    Takes one confirmed cause off a finding again, because another finding of the same run shows that a second cause fits too (owner decision D114).
    Returns $true when the finding had it.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [Parameter(Mandatory = $true)][string]$Cause)
    if ($null -eq $Finding.PSObject.Properties['ConfirmedCauses']) { return $false }
    $had = @($Finding.ConfirmedCauses | Where-Object { $null -ne $_ })
    $left = @($had | Where-Object { [string]$_.Cause -ne $Cause })
    if ($left.Count -eq $had.Count) { return $false }
    $Finding.ConfirmedCauses = [object[]]$left
    return $true
}

function Add-MspkiConfirmedCause {
    <#
    .SYNOPSIS
    Records on a finding that this run confirmed a cause (docs/FIX-MODE.md section 12.4): the only writer of ConfirmedCauses. Call it
    where the engine reads the fact, with the sentence that says what was observed. Throws, and changes nothing, for a cause the
    registry does not hold, an empty evidence sentence, a passing or "not applicable" finding, and a cause of class Retirement without
    a proof issued by Get-MspkiCaRetirementProof whose Proven is true.
    A finding whose own Confidence is not "Confirmed" gets nothing and nothing is thrown (AUDIT-6A A6A-17): the confidence is a fact
    of the run, not a mistake of the caller, and a finding the engine itself calls inferred cannot carry a confirmed cause.

    .PARAMETER Proof
    Required for a Retirement cause: the object Get-MspkiCaRetirementProof returned in this session.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Finding,
        [Parameter(Mandatory = $true)][string]$Cause,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Evidence,
        [AllowNull()]$Proof = $null
    )
    $def = Get-MspkiFixCause -Id $Cause
    if ($null -eq $def) { throw ('Add-MspkiConfirmedCause: "{0}" is not a cause of src/Knowledge/FixCauses.psd1.' -f $Cause) }
    if ([string]::IsNullOrWhiteSpace($Evidence)) { throw ('Add-MspkiConfirmedCause: the cause "{0}" needs the sentence that says what this run observed.' -f $Cause) }
    if ([string]$Finding.Status -in @('Pass', 'NotApplicable')) { throw ('Add-MspkiConfirmedCause: a finding with status {0} has no cause to repair.' -f [string]$Finding.Status) }
    if ($def.ContainsKey('Confirmable') -and $def['Confirmable'] -eq $false) { throw ('Add-MspkiConfirmedCause: the registry says the engine cannot confirm "{0}" yet.' -f $Cause) }
    if (-not (Test-MspkiFindingIsConfirmed -Finding $Finding)) { return }
    if ([string]$def['Class'] -eq 'Retirement') {
        $ok = $false
        if ($null -ne $Proof -and $null -ne $Proof.PSObject.Properties['Token'] -and [string]$Proof.Token -and $script:MspkiRetirementProofs.ContainsKey([string]$Proof.Token)) {
            $issued = $script:MspkiRetirementProofs[[string]$Proof.Token]
            $ok = ([object]::ReferenceEquals($issued, $Proof) -and $issued.Proven -eq $true -and [string]$issued.Cause -eq $Cause)
        }
        if (-not $ok) { throw ('Add-MspkiConfirmedCause: "{0}" is a retirement cause and needs a proof from Get-MspkiCaRetirementProof whose Proven is true.' -f $Cause) }
    }
    $list = New-Object System.Collections.ArrayList
    if ($null -ne $Finding.PSObject.Properties['ConfirmedCauses']) { foreach ($c in @($Finding.ConfirmedCauses)) { if ($null -ne $c) { [void]$list.Add($c) } } }
    foreach ($c in $list) { if ($null -ne $c.PSObject.Properties['Cause'] -and [string]$c.Cause -eq $Cause) { return } }
    [void]$list.Add([pscustomobject][ordered]@{ Cause = $Cause; Evidence = $Evidence.Trim() })
    $Finding | Add-Member -NotePropertyName 'ConfirmedCauses' -NotePropertyValue ([object[]]$list.ToArray()) -Force
}

function Test-MspkiFindingIsConfirmed {
    # Whether the finding's own Confidence is exactly "Confirmed". A finding without the field is not. Pure.
    param([AllowNull()]$Finding)
    if ($null -eq $Finding) { return $false }
    $p = $Finding.PSObject.Properties['Confidence']
    return ($null -ne $p -and [string]$p.Value -ceq 'Confirmed')
}

function Get-MspkiFindingConfirmedCause {
    <#
    .SYNOPSIS
    The causes a finding's run confirmed, as { Cause; Evidence } (live, or read back from results.json). Only entries that name a cause
    of the registry and carry an evidence sentence count: a bare id, an unknown id or an empty sentence is not a confirmed cause.
    A finding whose own Confidence is not "Confirmed" has none, whatever it carries (AUDIT-6A A6A-17).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding)
    $out = New-Object System.Collections.ArrayList
    if (-not (Test-MspkiFindingIsConfirmed -Finding $Finding)) { return @() }
    $prop = $Finding.PSObject.Properties['ConfirmedCauses']
    if ($null -eq $prop -or $null -eq $prop.Value) { return @() }
    foreach ($c in @($prop.Value)) {
        if ($null -eq $c -or $c -is [string] -or $null -eq $c.PSObject.Properties['Cause'] -or $null -eq $c.PSObject.Properties['Evidence']) { continue }
        $id = [string]$c.Cause; $ev = [string]$c.Evidence
        if (-not $id -or [string]::IsNullOrWhiteSpace($ev) -or $null -eq (Get-MspkiFixCause -Id $id)) { continue }
        [void]$out.Add([pscustomobject][ordered]@{ Cause = $id; Evidence = $ev.Trim() })
    }
    return $out.ToArray()
}
