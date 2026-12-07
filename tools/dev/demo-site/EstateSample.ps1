# DEVELOPER-ONLY (tools\dev, never shipped, never referenced by the product). The core of the estate sample (GUI-1, B5): takes the
# results document of a simulated run (or a test fixture) and adds what the "CAs and templates" page needs to be rendered and tested with
# generic names: a SECOND HIERARCHY under an offline standalone root, a template matrix with every cell state, and issued-certificate data.
#
# HONEST LABEL: this is a DERIVED SAMPLE, not analyser output. The base document is a real engine run of the simulated world; the second
# hierarchy, the extra matrix rows and columns and the issued rows are added here by hand, and everything that can be computed is computed
# by the product's own functions (Get-MspkiCaHierarchy, Get-MspkiIssuedCertificateSummary, ConvertTo-MspkiIssuedCertificateCsv,
# New-MspkiFinding, Set-MspkiFindingKey). A full engine run of a simulated second hierarchy is a ROADMAP item (the world would need its
# certificates, CRLs, directory objects and CA answers). Fictional names only: docs\DEMO-WORLD.md or docs\NAMING.md.
# Windows PowerShell 5.1. The MspkiHealthCheck module must be imported by the caller.

$script:EstateNames = @{
    Alcyone = @{
        Root2 = 'Alcyone Polaris Offline Root CA'; Sub2 = 'Alcyone Aurora Issuing CA'; Host2 = 'issuing-ca3.vault.alcyone-orbital.example'; Dc = ', DC=alcyone-orbital, DC=example'; NetBios = 'ALCYONE'
        Templates = @('Alcyone-Aurora-TLS', 'Alcyone-Aurora-Device', 'Alcyone-Aurora-User'); ExtraCa = 'Alcyone Regional Issuing CA {0:00}'; ExtraHost = 'issuing-r{0:00}.vault.alcyone-orbital.example'; ExtraTemplate = 'Alcyone-App-{0:000}'
        Pki = 'http://pki.alcyone-orbital.example/pki/'; Requesters = @('svc-scep', 'ground-web$', 'ground-laptop$', 'pki-admin', 'ops-analyst', 'svc-telemetry', 'dc-north$', 'groundstation-unit01$', 'svc-backup', 'web-admin', 'svc-deploy', 'flight-ops01$')
    }
    Example = @{
        Root2 = 'Example-Root-CA2'; Sub2 = 'Example-Sub-CA2'; Host2 = 'sub-ca02.pki.example.test'; Dc = ', DC=corp, DC=example, DC=test'; NetBios = 'CORP'
        Templates = @('Example-TLSWebServer', 'Example-ComputerAuth', 'Example-UserAuth'); ExtraCa = 'Example-Sub-CA{0:00}'; ExtraHost = 'sub-ca{0:00}.pki.example.test'; ExtraTemplate = 'ExampleApp{0:000}'
        Pki = 'http://pki.example.test/pki/'; Requesters = @('svc-ndes', 'web01$', 'ws01$', 'pki-admin', 'std-user', 'svc-app', 'dc01$', 'device01$', 'svc-backup', 'web-admin', 'svc-deploy', 'ws02$')
    }
}
# Settings a synthesised matrix row takes by the kind of template (REQUIREMENTS CT-02 fields).
$script:EstateTemplateKinds = @(
    @{ Suffix = 'TLS'; Purposes = 'Server Authentication (1.3.6.1.5.5.7.3.1)'; Validity = '2 years'; Subject = 'the request (the enrollee supplies the subject)'; Approval = $true; Key = 2048; Enroll = '2 other account(s) or group(s)'; Auto = 'nobody (no Allow entry grants it)' }
    @{ Suffix = 'Device'; Purposes = 'Client Authentication (1.3.6.1.5.5.7.3.2)'; Validity = '1 year'; Subject = 'built from Active Directory'; Approval = $false; Key = 2048; Enroll = 'Domain Computers, 2 other account(s) or group(s)'; Auto = 'Domain Computers, 2 other account(s) or group(s)' }
    @{ Suffix = 'User'; Purposes = 'Client Authentication (1.3.6.1.5.5.7.3.2), Secure Email (1.3.6.1.5.5.7.3.4)'; Validity = '1 year'; Subject = 'built from Active Directory'; Approval = $false; Key = 2048; Enroll = 'Domain Users, 2 other account(s) or group(s)'; Auto = 'Domain Users, 2 other account(s) or group(s)' }
    @{ Suffix = 'Code'; Purposes = 'Code Signing (1.3.6.1.5.5.7.3.3)'; Validity = '3 years'; Subject = 'built from Active Directory'; Approval = $true; Key = 4096; Enroll = '1 other account(s) or group(s)'; Auto = 'nobody (no Allow entry grants it)' }
)

function Get-EstateHex {
    # A stable 40-digit hex string for a name (a stand-in for a thumbprint or key identifier; nothing is hashed for security).
    param([string]$Text)
    $sha = [System.Security.Cryptography.SHA1]::Create()
    try { return (($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Text)) | ForEach-Object { $_.ToString('X2') }) -join '') } finally { $sha.Dispose() }
}

function New-EstateMatrixRow {
    # One matrix row with every CT-02 field, for a template the base run did not have.
    param([string]$Name, [int]$Kind, [string[]]$CaNames, [hashtable]$State = @{})
    $k = $script:EstateTemplateKinds[$Kind % $script:EstateTemplateKinds.Count]
    $text = @{ Confirmed = 'Published (the CA confirms)'; Referenced = 'Published (AD says so; the CA was not read)'; AdOnly = 'AD lists it, the CA does not offer it'; CaOnly = 'The CA offers it, AD does not list it'; None = '' }
    $cells = @(foreach ($c in $CaNames) { $s = $(if ($State.ContainsKey($c)) { [string]$State[$c] } else { 'None' }); [pscustomobject][ordered]@{ CA = $c; State = $s; Text = $text[$s] } })
    return [pscustomobject][ordered]@{
        Name = $Name; ObjectFound = $true; DisplayName = (($Name -replace '-', ' ') -replace '(\D)(\d)', '$1 $2'); SchemaVersion = 2; Oid = ('1.3.6.1.4.1.311.21.8.4718263.9937315.12810493.16219837.6011209.47.{0}' -f (700 + [math]::Abs($Name.GetHashCode()) % 9000))
        Purposes = $k.Purposes; Validity = $k.Validity; Renewal = '6 weeks'; SubjectFrom = $k.Subject; ManagerApproval = [bool]$k.Approval; RaSignatures = 0; MinimalKeySize = [int]$k.Key
        Enroll = $k.Enroll; AutoEnroll = $k.Auto; AclRead = $true; PublishedOn = @($cells | Where-Object { $_.State -ne 'None' }).Count; Cells = $cells; Risks = @()
    }
}

function Add-MspkiEstateSample {
    <#
    .SYNOPSIS
    Adds the second hierarchy, the matrix columns and rows and the issued-certificate data to a results document (changed in place and
    returned). -Folder: where issued-certificates.csv is written (the run folder of the sample; under out\ or a test drive).
    .PARAMETER IssuedState
    Read (every CA read), Capped (the first CA holds more than -IssuedRows), Partial (one CA refused, one read), ComponentMissing,
    Denied or NotRequested.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Document,
        [ValidateSet('Alcyone', 'Example')][string]$World = 'Alcyone',
        [int]$ExtraTemplates = 0, [int]$ExtraCas = 0, [int]$IssuedRows = 1800,
        [ValidateSet('Read', 'Capped', 'Partial', 'ComponentMissing', 'Denied', 'NotRequested')][string]$IssuedState = 'Read',
        [string]$Folder = '', [int]$Seed = 20261130,
        # GUI-7 Priority 3: also add a sample watch-list (Inventory.WatchList) and sample certificates of this computer
        # (Inventory.LocalCertificates), in the shapes the engine writes. Off by default: older callers get what they always got.
        [switch]$Certificates
    )
    $n = $script:EstateNames[$World]
    $doc = $Document
    $inv = $doc.Inventory
    $clock = [DateTime]::Parse([string]$doc.RunInfo.StartedUtc, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AdjustToUniversal, AssumeUniversal')
    $iso = { param([DateTime]$d) $d.ToString('yyyy-MM-ddTHH:mm:ssZ', [Globalization.CultureInfo]::InvariantCulture) }
    $set = { param($o, [string]$name, $value) $o | Add-Member -NotePropertyName $name -NotePropertyValue $value -Force }
    $rootDn = 'CN=' + $n.Root2
    $subDn = 'CN=' + $n.Sub2 + $n.Dc
    $rootSki = (Get-EstateHex ('ski:' + $n.Root2)); $subSki = (Get-EstateHex ('ski:' + $n.Sub2))
    $rootTp = (Get-EstateHex ('tp:' + $n.Root2)); $subTp = (Get-EstateHex ('tp:' + $n.Sub2))
    $cert = {
        param([string]$Subject, [string]$Issuer, [string]$Tp, [string]$Ski, [string]$Aki, [string]$Role, [string]$CaName, [DateTime]$From, [int]$Years, [string[]]$Sources)
        $to = $From.AddYears($Years)
        [pscustomobject][ordered]@{
            Thumbprint = $Tp; CAName = $CaName; AssociationBasis = $(if ($CaName) { 'CA:GetCAProperty' } else { '' }); Role = $Role; RoleBasis = 'Certificate'; Lifecycle = 'Current'; LifecycleBasis = ''
            LifecycleConfidence = $(if ($CaName) { 'Confirmed' } else { 'Inferred' }); Leftover = $false; Generation = 'V0.0'; Sources = @($Sources); ObjectNames = @()
            InEnrollmentServices = [bool]$CaName; InAIA = $true; InCertificationAuthorities = (-not $CaName); InNTAuth = [bool]$CaName
            Info = [pscustomobject][ordered]@{ Subject = $Subject; Issuer = $Issuer; Thumbprint = $Tp; Sha256 = ($Tp + $Tp.Substring(0, 24)); SerialNumber = $Tp.Substring(0, 32); NotBefore = (& $iso $From); NotAfter = (& $iso $to)
                DaysLeft = [math]::Round(($to - $clock).TotalDays, 2); SelfIssued = ($Subject -eq $Issuer); IsCA = $true; PathLength = $(if ($CaName) { 0 } else { $null }); KeyUsage = 'KeyCertSign, CrlSign, DigitalSignature'
                KeyAlgorithm = 'RSA'; KeySize = 4096; SignatureAlgorithm = 'sha256RSA'; SubjectKeyId = $Ski; AuthorityKeyId = $Aki; CAVersion = 'V0.0'; CertIndex = 0; KeyIndex = 0; PreviousCAHash = '' }
        }
    }
    $newCa = {
        param([string]$Name, [string]$HostName, [string[]]$Templates, [string]$Tp, [bool]$Read)
        $props = $null
        if ($Read) { $props = [pscustomobject][ordered]@{ CAType = 1; CATypeName = 'EnterpriseSubordinate'; CAName = $Name; SanitizedCAName = $Name; DnsName = $HostName; ParentCA = ''; Templates = @($Templates | ForEach-Object { [pscustomobject]@{ Name = $_; Oid = '' } }); SigningCertCount = 1; SigningCertificates = @(); PropertyErrors = @() } }
        [pscustomobject][ordered]@{ Name = $Name; CommonName = $Name; DisplayName = $Name; DnsHostName = $HostName; Config = ('{0}\{1}' -f $HostName, $Name)
            DistinguishedName = ('CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration{1}' -f $Name, ($n.Dc -replace ', ', ','))
            WhenCreated = (& $iso $clock.AddDays(-40)); WhenChanged = (& $iso $clock.AddDays(-9)); Templates = @($Templates); EnrollmentServers = @(); CertificateThumbprints = @($Tp); CertificateErrors = @(); Properties = $props }
    }

    # --- The second hierarchy: an offline standalone root (certificate in AD only) and an Enterprise subordinate CA under it -------------
    $existingCas = @($inv.EnterpriseCAs | Where-Object { $null -ne $_ })
    $caList = New-Object System.Collections.ArrayList
    foreach ($c in $existingCas) { [void]$caList.Add($c) }
    $certList = New-Object System.Collections.ArrayList
    foreach ($c in @($inv.CACertificates | Where-Object { $null -ne $_ })) { [void]$certList.Add($c) }
    [void]$certList.Add((& $cert $rootDn $rootDn $rootTp $rootSki '' 'StandaloneRoot' '' $clock.AddDays(-45) 20 @('AD:CertificationAuthorities', 'AD:AIA')))
    [void]$certList.Add((& $cert $subDn $rootDn $subTp $subSki $rootSki 'EnterpriseSubordinate' $n.Sub2 $clock.AddDays(-40) 10 @('CA:GetCAProperty', 'AD:EnrollmentServices', 'AD:AIA', 'AD:NTAuthCertificates')))
    [void]$caList.Add((& $newCa $n.Sub2 $n.Host2 @($n.Templates) $subTp $true))
    # Extra CAs for scale: under the two roots in turn; the second extra CA was not read (AD only).
    $extraCaNames = New-Object System.Collections.ArrayList
    for ($i = 1; $i -le $ExtraCas; $i++) {
        $name = $n.ExtraCa -f ($i + 2); $hostName = $n.ExtraHost -f ($i + 2)
        $tp = Get-EstateHex ('tp:' + $name); $ski = Get-EstateHex ('ski:' + $name)
        $underNew = (($i % 2) -eq 1)
        $parentSki = $rootSki; $parentDn = $rootDn
        if (-not $underNew) {
            $r = @($certList | Where-Object { $_.Info.SelfIssued -and [string]$_.Info.Subject -ne $rootDn })[0]
            if ($null -ne $r) { $parentSki = [string]$r.Info.SubjectKeyId; $parentDn = [string]$r.Info.Subject }
        }
        [void]$certList.Add((& $cert ('CN=' + $name + $n.Dc) $parentDn $tp $ski $parentSki 'EnterpriseSubordinate' $name $clock.AddDays(-400 + $i) 5 @('CA:GetCAProperty', 'AD:EnrollmentServices', 'AD:AIA', 'AD:NTAuthCertificates')))
        [void]$caList.Add((& $newCa $name $hostName @() $tp ($i -ne 2)))
        [void]$extraCaNames.Add($name)
    }
    & $set $inv 'EnterpriseCAs' $caList.ToArray()
    & $set $inv 'CACertificates' $certList.ToArray()

    # --- The matrix: keep the base run's rows, add a cell per new CA, add the new templates -------------------------------------------------
    $m = $null
    if ($null -ne $inv.PSObject.Properties['TemplateMatrix']) { $m = $inv.TemplateMatrix }
    $rows = New-Object System.Collections.ArrayList
    $caRows = New-Object System.Collections.ArrayList
    if ($null -ne $m) { foreach ($r in @($m.Templates)) { [void]$rows.Add($r) }; foreach ($c in @($m.CAs)) { [void]$caRows.Add($c) } }
    else {
        # A base without a matrix (an older fixture): one row per template name the CAs list in AD.
        $state = @{}
        foreach ($c in $existingCas) { foreach ($t in @($c.Templates | Where-Object { $_ })) { if (-not $state.ContainsKey([string]$t)) { $state[[string]$t] = @{} }; $state[[string]$t][[string]$c.Name] = $(if ($null -ne $c.Properties) { 'Confirmed' } else { 'Referenced' }) } }
        $k = 0
        foreach ($t in ($state.Keys | Sort-Object)) { [void]$rows.Add((New-EstateMatrixRow -Name $t -Kind $k -CaNames @($existingCas | ForEach-Object { [string]$_.Name }) -State $state[$t])); $k++ }
        foreach ($c in $existingCas) { $ad = @($c.Templates | Where-Object { $_ }).Count; [void]$caRows.Add([pscustomobject][ordered]@{ Name = [string]$c.Name; Config = [string]$c.Config; ListSource = $(if ($null -ne $c.Properties) { 'AD and the CA' } else { 'AD only (the CA was not read)' }); AdCount = $ad; CaCount = $(if ($null -ne $c.Properties) { $ad } else { $null }); Disagreements = 0; PublishesNothing = ($ad -eq 0) }) }
        foreach ($t in @('ExchangeUser', 'IPSECIntermediateOffline', 'SmartcardLogon', 'CEPEncryption')) { if (-not $state.ContainsKey($t)) { [void]$rows.Add((New-EstateMatrixRow -Name $t -Kind 2 -CaNames @($existingCas | ForEach-Object { [string]$_.Name }))) } }
    }
    $newCaNames = @($n.Sub2) + @($extraCaNames)
    $text = @{ Confirmed = 'Published (the CA confirms)'; Referenced = 'Published (AD says so; the CA was not read)'; AdOnly = 'AD lists it, the CA does not offer it'; CaOnly = 'The CA offers it, AD does not list it'; None = '' }
    foreach ($r in $rows) { & $set $r 'Cells' (@($r.Cells) + @($newCaNames | ForEach-Object { [pscustomobject][ordered]@{ CA = $_; State = 'None'; Text = '' } })) }
    $allCa = @($caRows | ForEach-Object { [string]$_.Name }) + $newCaNames
    # The three templates of the sub CA under the offline root: two confirmed, one that AD lists and the CA does not offer (a disagreement).
    $k = 0
    foreach ($t in $n.Templates) {
        $st = @{}; $st[$n.Sub2] = $(if ($k -eq 2) { 'AdOnly' } else { 'Confirmed' })
        [void]$rows.Add((New-EstateMatrixRow -Name $t -Kind $k -CaNames $allCa -State $st)); $k++
    }
    # Extra templates for scale: every extra CA publishes a share of them; a few sit on no CA.
    $rnd = New-Object System.Random($Seed)
    for ($i = 1; $i -le $ExtraTemplates; $i++) {
        $st = @{}
        if (($i % 7) -ne 0) {
            foreach ($c in $allCa) { if ($rnd.Next(100) -lt 22) { $unread = ($extraCaNames.Count -ge 2 -and $c -eq $extraCaNames[1]); $st[$c] = $(if ($unread) { 'Referenced' } else { 'Confirmed' }) } }
        }
        [void]$rows.Add((New-EstateMatrixRow -Name ($n.ExtraTemplate -f $i) -Kind $i -CaNames $allCa -State $st))
    }
    foreach ($c in $newCaNames) {
        $ad = 0; $own = 0; $dis = 0
        foreach ($r in $rows) { $cell = @($r.Cells | Where-Object { $_.CA -eq $c })[0]; switch ([string]$cell.State) { 'Confirmed' { $ad++; $own++ } 'Referenced' { $ad++ } 'AdOnly' { $ad++; $dis++ } 'CaOnly' { $own++; $dis++ } } }
        $read = -not ($extraCaNames.Count -ge 2 -and $c -eq $extraCaNames[1])
        $caObj = @($caList | Where-Object { $_.Name -eq $c })[0]
        [void]$caRows.Add([pscustomobject][ordered]@{ Name = $c; Config = [string]$caObj.Config; ListSource = $(if ($read) { 'AD and the CA' } else { 'AD only (the CA was not read)' }); AdCount = $ad; CaCount = $(if ($read) { $own } else { $null }); Disagreements = $dis; PublishesNothing = ($ad -eq 0 -and $own -eq 0) })
        & $set $caObj 'Templates' @($rows | Where-Object { @($_.Cells | Where-Object { $_.CA -eq $c -and $_.State -in @('Confirmed', 'Referenced', 'AdOnly') }).Count -gt 0 } | ForEach-Object { [string]$_.Name })
    }
    foreach ($r in $rows) { & $set $r 'PublishedOn' (@($r.Cells | Where-Object { $_.State -ne 'None' }).Count); foreach ($cell in $r.Cells) { & $set $cell 'Text' $text[[string]$cell.State] } }
    $sorted = @($rows | Sort-Object { [string]$_.Name })

    # --- Findings for the new objects (made with the product's own constructor) ---------------------------------------------------------
    $findings = New-Object System.Collections.ArrayList
    foreach ($f in @($doc.Findings | Where-Object { $null -ne $_ })) { [void]$findings.Add($f) }
    $stamp = (& $iso $clock.AddSeconds(31))
    $add = {
        param([hashtable]$P, [string[]]$EntityIds = @())
        $f = New-MspkiFinding @P
        $id = 'F{0:0000}' -f (9000 + $findings.Count)
        & $set $f 'Id' $id; & $set $f 'Timestamp' $stamp; & $set $f 'EntityIds' @($EntityIds)
        [void]$findings.Add($f)
        return $f
    }
    $caId = 'ca:' + ('{0}\{1}' -f $n.Host2, $n.Sub2).ToLowerInvariant()
    $rootCertId = 'cacert:' + $rootTp.ToLowerInvariant(); $subCertId = 'cacert:' + $subTp.ToLowerInvariant()
    $src = @('AD:EnrollmentServices', 'CA:GetCAProperty')
    $null = & $add @{ Category = 'CA'; Target = $n.Sub2; Status = 'Pass'; StatusCode = 'OK'; Sources = $src; Confidence = 'Confirmed'; Stage = 'Discovery'; Role = 'IssuingCA'; RelatedCA = $n.Sub2
        Message = ('CA properties of {0} were read ({1}).' -f $n.Sub2, $n.Host2); Evidence = @('Sample data: added by tools\dev (derived sample, not analyser output).') } @($caId)
    $null = & $add @{ Category = 'Hierarchy'; Target = $rootDn; Status = 'Pass'; StatusCode = 'OK'; Sources = @('AD:CertificationAuthorities'); Confidence = 'Confirmed'; Stage = 'Analysis'; RelatedCA = $n.Sub2
        Message = ('{0} is an offline standalone root: it is trusted in Active Directory and signed {1}. It is expected to be switched off; its certificate is valid for 20 years.' -f $n.Root2, $n.Sub2); Evidence = @('Sample data: added by tools\dev.') } @($rootCertId)
    $null = & $add @{ Category = 'CRL'; Target = $rootDn; Status = 'Pass'; StatusCode = 'OK'; Sources = @('HTTP', 'CRL'); Confidence = 'Confirmed'; Stage = 'Analysis'; Endpoint = ($n.Pki + ($n.Root2 -replace ' ', '%20') + '.crl'); RelatedCA = $n.Sub2
        Message = ('base CRL of {0} at {1}{2}.crl: valid, next update in 5 months.' -f $rootDn, $n.Pki, $n.Root2); Evidence = @('Sample data: added by tools\dev.') } @($rootCertId)
    $null = & $add @{ Category = 'CRL'; Target = $subDn; Status = 'Pass'; StatusCode = 'OK'; Sources = @('HTTP', 'CRL'); Confidence = 'Confirmed'; Stage = 'Analysis'; Endpoint = ($n.Pki + ($n.Sub2 -replace ' ', '%20') + '.crl'); RelatedCA = $n.Sub2
        Message = ('base CRL of {0} at {1}{2}.crl: valid, next update in 6 days.' -f $subDn, $n.Pki, $n.Sub2); Evidence = @('Sample data: added by tools\dev.') } @($subCertId, $caId)
    $null = & $add @{ Category = 'ADContainer'; Target = $n.Sub2; Status = 'Warning'; StatusCode = 'CONFIG_MISMATCH'; Sources = @('AD:EnrollmentServices:certificateTemplates', 'CA:GetCAProperty'); Confidence = 'Confirmed'; Stage = 'Analysis'; RelatedCA = $n.Sub2
        Message = ('The templates published in AD for {0} differ from the templates the CA reports (1 only in AD, 0 only on the CA).' -f $n.Sub2); Evidence = @('Templates on the Enrollment Services object (AD): 3', 'Templates the CA reports it can issue: 2', ('In AD only: {0}' -f $n.Templates[2]))
        Notes = 'Review only. This can be AD replication delay or an update that did not complete. Clients use the AD list to find templates; the CA decides what it issues.' } @($caId)
    $risk = & $add @{ Category = 'Template'; Target = $n.Templates[0]; Status = 'Warning'; StatusCode = 'CONFIG_RISK'; Sources = @('AD:CertificateTemplates'); Confidence = 'Confirmed'; Stage = 'Analysis'; Role = 'Template'; RelatedCA = $n.Sub2
        Message = ('Template {0} lets the requester supply the subject and is published on {1}; a request for any name is issued once a CA manager approves it.' -f $n.Templates[0], $n.Sub2)
        Evidence = @('Subject: supplied in the request', 'Manager approval: required', ('Published on: {0}' -f $n.Sub2), 'Sample data: added by tools\dev.') } @(('template:' + $n.Templates[0].ToLowerInvariant()))
    if ($Certificates) {
        # GUI-7 Priority 3c: a finding with the words the NDES stage writes when an address the user listed confirmed the server (D34).
        $ndesHost = 'ndes01.' + $(if ($World -eq 'Example') { 'corp.example.test' } else { 'alcyone-orbital.example' })
        $null = & $add @{ Category = 'NDES'; Target = $ndesHost; Status = 'Pass'; StatusCode = 'OK'; Sources = @('AD:CertificateTemplates', 'User:WatchAddress'); Confidence = 'Confirmed'; Stage = 'Analysis'; Role = 'NDESEndpoint'; RelatedCA = $n.Sub2
            Message = ('NDES on {0} answers and its CA certificates chain to {1}. Confirmed through an address you listed (http://{0}/scep).' -f $ndesHost, $n.Sub2); Evidence = @('Sample data: added by tools\dev.') } @()
    }
    & (Get-Module MspkiHealthCheck) { param($f) [void](Set-MspkiFindingKey -Findings $f) } @($findings.ToArray())
    $riskRow = @($sorted | Where-Object { $_.Name -eq $n.Templates[0] })[0]
    & $set $riskRow 'Risks' @([pscustomobject][ordered]@{ Id = [string]$risk.Id; Key = [string]$risk.Key; Status = 'Warning'; StatusCode = 'CONFIG_RISK'; Message = [string]$risk.Message })
    & $set $doc 'Findings' $findings.ToArray()

    $counts = [pscustomobject][ordered]@{ Templates = $sorted.Count; CAs = $caRows.Count; PublishedNowhere = @($sorted | Where-Object { $_.PublishedOn -eq 0 }).Count; CAsPublishingNothing = @($caRows | Where-Object { $_.PublishesNothing }).Count
        Disagreements = [int](@($caRows | Measure-Object -Property Disagreements -Sum).Sum); MissingObjects = @($sorted | Where-Object { $_.ObjectFound -eq $false }).Count }
    & $set $inv 'TemplateMatrix' ([pscustomobject][ordered]@{ TemplatesRead = $true; CAs = $caRows.ToArray(); Templates = $sorted; Counts = $counts })
    & $set $inv 'Hierarchy' (Get-MspkiCaHierarchy -Inventory $inv)

    # --- The object graph: the new CA and the two certificates, so the map and the Objects page know the second hierarchy -----------------
    if ($null -ne $doc.Graph -and $null -ne $doc.Graph.PSObject.Properties['Entities']) {
        $ent = @($doc.Graph.Entities); $rel = @($doc.Graph.Relations); $obs = @($doc.Graph.Observations)
        $cp = { param($c, [string]$role) [pscustomobject][ordered]@{ AuthorityKeyId = [string]$c.Info.AuthorityKeyId; CAName = [string]$c.CAName; CAVersion = 'V0.0'; Generation = 'V0.0'; Issuer = [string]$c.Info.Issuer; KeyAlgorithm = 'RSA'; KeySize = 4096; Lifecycle = 'Current'
                LifecycleConfidence = [string]$c.LifecycleConfidence; NotAfter = [string]$c.Info.NotAfter; NotBefore = [string]$c.Info.NotBefore; Role = $role; SelfIssued = [bool]$c.Info.SelfIssued; SerialNumber = [string]$c.Info.SerialNumber
                SignatureAlgorithm = 'sha256RSA'; Subject = [string]$c.Info.Subject; SubjectKeyId = [string]$c.Info.SubjectKeyId } }
        $rc = @($certList | Where-Object { $_.Thumbprint -eq $rootTp })[0]; $sc = @($certList | Where-Object { $_.Thumbprint -eq $subTp })[0]
        $ent += [pscustomobject]@{ Id = $rootCertId; Type = 'CACertificate'; Name = $rootDn; Properties = (& $cp $rc 'StandaloneRoot') }
        $ent += [pscustomobject]@{ Id = $subCertId; Type = 'CACertificate'; Name = $subDn; Properties = (& $cp $sc 'EnterpriseSubordinate') }
        $ent += [pscustomobject]@{ Id = $caId; Type = 'CA'; Name = $n.Sub2; Properties = [pscustomobject][ordered]@{ CAType = 'EnterpriseSubordinate'; CommonName = $n.Sub2; Config = ('{0}\{1}' -f $n.Host2, $n.Sub2); DnsHostName = $n.Host2; Kind = 'Enterprise'; PropertiesRead = $true } }
        $rel += [pscustomobject]@{ From = $subCertId; Type = 'issuedBy'; To = $rootCertId; Sources = @('Certificate:AuthorityKeyIdentifier'); Confidence = 'Confirmed' }
        $rel += [pscustomobject]@{ From = $subCertId; Type = 'certificateOf'; To = $caId; Sources = @('CA signing certificate (GetCAProperty)'); Confidence = 'Referenced' }
        $obs += [pscustomobject]@{ EntityId = $rootCertId; Kind = 'Seen'; Source = 'AD'; Location = ('CN={0},CN=Certification Authorities,CN=Public Key Services,CN=Services,CN=Configuration{1}' -f $n.Root2, ($n.Dc -replace ', ', ',')); Confidence = 'Confirmed'; Detail = 'cACertificate'; Timestamp = $stamp }
        $obs += [pscustomobject]@{ EntityId = $subCertId; Kind = 'Seen'; Source = 'CA'; Location = ('{0}\{1}' -f $n.Host2, $n.Sub2); Confidence = 'Confirmed'; Detail = 'CA signing certificate'; Timestamp = $stamp }
        $obs += [pscustomobject]@{ EntityId = $caId; Kind = 'Seen'; Source = 'AD'; Location = ('CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration{1}' -f $n.Sub2, ($n.Dc -replace ', ', ',')); Confidence = 'Confirmed'; Detail = 'pKIEnrollmentService'; Timestamp = $stamp }
        & $set $doc.Graph 'Entities' @($ent | Sort-Object { [string]$_.Id })
        & $set $doc.Graph 'Relations' $rel
        & $set $doc.Graph 'Observations' $obs
        if ($null -ne $doc.Graph.PSObject.Properties['Counts'] -and $null -ne $doc.Graph.Counts) { & $set $doc.Graph.Counts 'Entities' @($ent).Count; & $set $doc.Graph.Counts 'Relations' @($rel).Count; & $set $doc.Graph.Counts 'Observations' @($obs).Count }
    }

    # --- Decommission readiness (FINISH-1 Part C): worked out at the end, as a run does, from the sample's own inventory and findings ---------
    $ready = {
        try {
            $dr = & (Get-Module MspkiHealthCheck) { param($i, $f, $now) Get-MspkiDecommissionReadiness -Inventory $i -Findings $f -Now $now } $inv @($doc.Findings | Where-Object { $null -ne $_ }) $clock
            & $set $inv 'DecommissionReadiness' $dr
        }
        catch { $null = $_ }
        # The address table (FINISH-1 Part C), when the base results do not carry it: rebuilt from the leads, as the model does.
        try {
            if ($null -eq $inv.PSObject.Properties['EndpointTable'] -or $null -eq $inv.EndpointTable) {
                $et = & (Get-Module MspkiHealthCheck) { param($i, $f) Get-MspkiEndpointTable -Inventory $i -Findings $f } $inv @($doc.Findings | Where-Object { $null -ne $_ })
                & $set $inv 'EndpointTable' $et
            }
        }
        catch { $null = $_ }
        # GUI-7 Priority 3: a sample watch-list and sample certificates of this computer (the engine's row shapes; fictional names).
        if ($Certificates) {
            $zone = $(if ($World -eq 'Example') { 'corp.example.test' } else { 'alcyone-orbital.example' })
            $until = { param([int]$days) & $iso ($clock.AddDays($days).AddHours(3)) }
            $chainOf = {
                param([string]$name, [int]$days)
                @(
                    [pscustomobject][ordered]@{ Name = $name; Subject = 'CN=' + $name; Role = 'Server'; Thumbprint = (Get-EstateHex ('watch:' + $name)); NotAfter = (& $until $days); DaysLeft = $days }
                    [pscustomobject][ordered]@{ Name = $n.Sub2; Subject = $subDn; Role = 'CA'; Thumbprint = $subTp; NotAfter = (& $until 1310); DaysLeft = 1310 }
                    [pscustomobject][ordered]@{ Name = $n.Root2; Subject = $rootDn; Role = 'Root'; Thumbprint = $rootTp; NotAfter = (& $until 5480); DaysLeft = 5480 }
                )
            }
            $wrow = {
                param([string]$address, [string]$hostName, [int]$port, [string]$status, [string]$code, [string]$cn, [int]$days, [bool]$trusted, [bool]$match, [string[]]$dns, [string[]]$problems, [string[]]$errors)
                [pscustomobject][ordered]@{
                    Address = $address; Host = $hostName; Port = $port; Url = ('https://{0}:{1}/' -f $hostName, $port); Valid = $true; Reason = ''; Contacted = $true; Status = $status; Code = $code; Protocol = 'Tls12'
                    Subject = 'CN=' + $cn; Issuer = $(if ($trusted) { $subDn } else { 'CN=' + $cn }); Thumbprint = (Get-EstateHex ('watch:' + $cn)); SerialNumber = (Get-EstateHex ('serial:' + $cn)).Substring(0, 24)
                    NotBefore = (& $until ($days - 365)); NotAfter = (& $until $days); DaysLeft = $days; DnsNames = @($dns); IpAddresses = @()
                    Chain = $(if ($trusted) { & $chainOf $cn $days } else { @([pscustomobject][ordered]@{ Name = $cn; Subject = 'CN=' + $cn; Role = 'Server'; Thumbprint = (Get-EstateHex ('watch:' + $cn)); NotAfter = (& $until $days); DaysLeft = $days }) })
                    ChainTrusted = $trusted; ChainErrors = @($errors); NameUsed = $hostName; NameMatch = $match; MatchedBy = $(if ($match) { 'DNS name' } else { '' }); Problems = @($problems); ElapsedMs = 41; FindingId = ''
                }
            }
            $w = @(
                (& $wrow ('https://portal.' + $zone + '/') ('portal.' + $zone) 443 'Pass' 'OK' ('portal.' + $zone) 212 $true $true @(('portal.' + $zone), ('www.' + $zone)) @() @()),
                (& $wrow ('intranet.' + $zone) ('intranet.' + $zone) 443 'Warning' 'OBJECT_EXPIRING' ('intranet.' + $zone) 12 $true $true @('intranet.' + $zone) @(('the server certificate expires in 12 day(s), on {0} (warning window 30 days)' -f (& $until 12))) @()),
                (& $wrow ('fw01.' + $zone + ':8443') ('fw01.' + $zone) 8443 'Fail' 'TLS_UNTRUSTED_ROOT' 'firewall' 903 $false $false @() @('the chain ends at firewall, a root this computer does not trust', ('the name used, fw01.{0}, is not in the certificate, which holds no alternative names (subject CN=firewall)' -f $zone)) @('UntrustedRoot')),
                [pscustomobject][ordered]@{ Address = '192.0.2.10'; Host = '192.0.2.10'; Port = 443; Url = 'https://192.0.2.10:443/'; Valid = $true; Reason = ''; Contacted = $true; Status = 'Warning'; Code = 'TCP_FAIL'; Protocol = ''
                    Subject = ''; Issuer = ''; Thumbprint = ''; SerialNumber = ''; NotBefore = ''; NotAfter = ''; DaysLeft = $null; DnsNames = @(); IpAddresses = @(); Chain = @(); ChainTrusted = $null; ChainErrors = @()
                    NameUsed = '192.0.2.10'; NameMatch = $null; MatchedBy = ''; Problems = @('the certificate could not be read: no TCP connection to port 443'); ElapsedMs = 5003; FindingId = '' }
            )
            & $set $inv 'WatchList' ([pscustomobject][ordered]@{ Rows = $w; Counts = [pscustomobject][ordered]@{ Addresses = 4; Refused = 0; Contacted = 4; Passing = 1; Warning = 2; Failing = 1; Unreadable = 1 } })
            $lrow = {
                param([string]$cn, [string]$tpl, [int]$days, [string]$stores, [string]$origin, [string]$dns)
                [pscustomobject][ordered]@{ Subject = 'CN=' + $cn; IssuedBy = $n.Sub2; Issuer = $subDn; Template = $tpl; NotBefore = (& $until ($days - 365)); NotAfter = (& $until $days); DaysLeft = $days; Expired = ($days -lt 0)
                    Stores = $stores; Origin = $origin; DnsNames = $dns; Thumbprint = (Get-EstateHex ('local:' + $cn + $tpl)) }
            }
            $l = @(
                (& $lrow ('ws01-old.' + $zone) $n.Templates[1] -41 'LocalMachine\My' 'Autoenrollment' ('ws01-old.' + $zone)),
                (& $lrow 'std-user' $n.Templates[2] 9 'CurrentUser\My' 'Autoenrollment' ''),
                (& $lrow ('ws01.' + $zone) $n.Templates[1] 148 'LocalMachine\My' 'Autoenrollment' ('ws01.' + $zone)),
                (& $lrow ('ws01.' + $zone) $n.Templates[0] 301 'LocalMachine\My' 'Requested by hand' ('ws01.' + $zone))
            )
            & $set $inv 'LocalCertificates' ([pscustomobject][ordered]@{ Rows = $l; Counts = [pscustomobject][ordered]@{ Certificates = 4; Expired = 1; Expiring30 = 1; FromDiscoveredCa = 4 } })
        }
    }

    # --- Issued certificates ---------------------------------------------------------------------------------------------------------------
    if ($null -ne $doc.RunInfo.PSObject.Properties['Parameters'] -and $null -ne $doc.RunInfo.Parameters) { & $set $doc.RunInfo.Parameters 'IncludeIssuedCertificates' ($IssuedState -ne 'NotRequested'); & $set $doc.RunInfo.Parameters 'IssuedCertificateMaxRows' 50000 }
    if ($IssuedState -eq 'NotRequested') { if ($null -ne $inv.PSObject.Properties['IssuedCertificates']) { $inv.PSObject.Properties.Remove('IssuedCertificates') }; & $ready; return $doc }
    $published = @($sorted | Where-Object { $_.PublishedOn -gt 0 } | ForEach-Object { [string]$_.Name })
    $issuedCas = New-Object System.Collections.ArrayList
    $allRows = New-Object System.Collections.ArrayList
    $caIndex = 0
    foreach ($c in @($caList)) {
        $caIndex++
        $status = 'Read'
        if ($IssuedState -eq 'ComponentMissing') { $status = 'Unsupported' }
        elseif ($IssuedState -eq 'Denied') { $status = 'PermissionDenied' }
        elseif ($null -eq $c.Properties) { $status = 'PermissionDenied' }
        elseif ($IssuedState -eq 'Partial' -and $caIndex -eq 1) { $status = 'PermissionDenied' }
        elseif ($IssuedState -eq 'Capped' -and $c.Name -eq $n.Sub2) { $status = 'Truncated' }
        $caRowsList = New-Object System.Collections.ArrayList
        if ($status -in @('Read', 'Truncated')) {
            $names = @($c.Templates | Where-Object { $_ })
            # A root that only signs CAs issues a handful; an issuing CA takes its share of -IssuedRows.
            $want = $(if ($names.Count -le 3 -and $c.Name -ne $n.Sub2) { [math]::Min(4, $IssuedRows) } elseif ($status -eq 'Truncated') { $IssuedRows } else { [math]::Max(1, [int]($IssuedRows / [math]::Max(1, ($caList.Count - 1)))) })
            if ($names.Count -eq 0) { $want = 0 }
            $retired = $n.ExtraTemplate -f 999
            for ($i = 1; $i -le $want; $i++) {
                $tpl = $names[$rnd.Next($names.Count)]
                if (($i % 37) -eq 0) { $tpl = $retired }
                $who = $n.Requesters[[int]([math]::Floor([math]::Pow($rnd.NextDouble(), 2.2) * $n.Requesters.Count))]
                $from = $clock.AddDays(-1 * $rnd.Next(1, 720)).AddMinutes($rnd.Next(0, 1440))
                $to = $from.AddDays($(if (($i % 5) -eq 0) { 730 } else { 365 }))
                if (($i % 29) -eq 0) { $to = $clock.AddDays($rnd.Next(1, 88)) }
                $serial = (Get-EstateHex ('{0}:{1}' -f $c.Name, $i)).Substring(0, 38)
                [void]$caRowsList.Add([pscustomobject][ordered]@{ CA = [string]$c.Name; RequestId = $i; Template = $tpl; Requester = ('{0}\{1}' -f $n.NetBios, $who); CommonName = $(if ($who.EndsWith('$')) { $who.TrimEnd('$') + ($n.Dc -replace ', DC=', '.' -replace '^\.', '.') } else { $who })
                        NotBefore = (& $iso $from); NotAfter = (& $iso $to); SerialNumber = $serial; Status = $(if (($i % 41) -eq 0) { 'Revoked' } else { 'Issued' }) })
            }
        }
        $sum = $null
        if ($status -in @('Read', 'Truncated')) { $sum = & (Get-Module MspkiHealthCheck) { param($r, $now, $pub) Get-MspkiIssuedCertificateSummary -Rows $r -Now $now -PublishedTemplates $pub } @($caRowsList.ToArray()) $clock $published }
        [void]$issuedCas.Add([pscustomobject][ordered]@{ CA = [string]$c.Name; Config = [string]$c.Config; Status = $status; Rows = $caRowsList.Count; Truncated = ($status -eq 'Truncated'); Pages = [int][math]::Ceiling($caRowsList.Count / 5000.0); ElapsedMs = (40 + $caRowsList.Count / 20); Summary = $sum })
        foreach ($r in $caRowsList) { [void]$allRows.Add($r) }
    }
    & $set $inv 'IssuedCertificates' ([pscustomobject][ordered]@{ Requested = $true; MaxRows = $(if ($IssuedState -eq 'Capped') { $IssuedRows } else { 50000 }); CAs = $issuedCas.ToArray() })
    if ($Folder -and $allRows.Count -gt 0) {
        $csv = & (Get-Module MspkiHealthCheck) { param($r) ConvertTo-MspkiIssuedCertificateCsv -Rows $r } @($allRows.ToArray())
        [System.IO.File]::WriteAllText((Join-Path $Folder 'issued-certificates.csv'), $csv, (New-Object System.Text.UTF8Encoding($true)))
    }
    & $ready
    return $doc
}
