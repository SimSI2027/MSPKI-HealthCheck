#Requires -Version 5.1
# Migration Planner (NIGHT-2, MIG-1): the runbook, the Migration view model and the plan itself. PURE: built from the facts and rules of
# src/Model/MigrationPlan.ps1; nothing is read on the network and nothing is run. Runbook commands are text for a person (design
# section 2): no product code runs, loads or dot-sources them (tests/Night2.Migration.Tests.ps1).

function Get-MspkiMigrationPlaceholder {
    # The values a runbook text may name, from confirmed or inferred evidence only; anything else is <UNRESOLVED: ...> (design section 5).
    param($Subject, $Facts, [object[]]$Rules, [string]$TargetHost = '', [string]$TargetOS = '', $RoleFacts = $null)
    $kb = Get-MspkiMigrationKnowledge
    $f = { param($id) Get-MspkiMigrationFactValue $Facts $id }
    $un = { param($what) '<UNRESOLVED: ' + $what + '>' }
    $val = { param($id, $what) $x = & $f $id; if ($null -ne $x -and $x.State -in @('Confirmed', 'Inferred') -and $null -ne $x.Value -and [string]$x.Value -ne '') { [string]$x.Value } else { & $un $what } }
    $ph = @{}
    $ph.CAName = [string]$Facts.CA
    # The backup file has the CA's name; which name Windows gives it for a CA name that cannot be a file name was not checked: not guessed.
    $ph.BackupKeyFile = $(if ([string]$Facts.CA -match '^[A-Za-z0-9 ._()-]+$') { [string]$Facts.CA + '.p12' } else { '<THE .P12 FILE IN IT>' })
    $ph.Config = & $val 'ca.config' 'configuration string (the CA did not answer this run)'
    $src = [string]$Subject.Host
    $ph.SourceHost = $(if ($src) { $src } else { 'the offline root computer' })
    $ph.SourceShort = $(if ($src) { (Get-MspkiMigrationShortName $src).ToUpperInvariant() } else { & $un 'computer name of the offline root (not in the directory)' })
    $ph.TargetHost = $(if ($TargetHost) { $TargetHost } else { '<NEW SERVER>' })
    $ph.TargetOS = $(if ($TargetOS) { $TargetOS } else { '<NEW SERVER WINDOWS VERSION>' })
    $ph.Domain = $(if ($src -and $src.Contains('.')) { $src.Substring($src.IndexOf('.') + 1) } else { & $un 'domain of the target' })
    $type = & $f 'ca.type'
    $ph.CAType = $(if ($type.State -in @('Confirmed', 'Inferred')) { Get-MspkiMigrationWord -Kind CaType -Value ([string]$type.Value) } else { & $un 'CA type (the CA did not answer this run)' })
    $ph.CATypeParameter = $(switch ([string]$type.Value) { 'EnterpriseRoot' { 'EnterpriseRootCa' } 'EnterpriseSubordinate' { 'EnterpriseSubordinateCa' } 'StandaloneRoot' { 'StandaloneRootCa' } 'StandaloneSubordinate' { 'StandaloneSubordinateCa' } default { & $un 'CA type' } })
    $cert = & $f 'ca.cert'
    $ph.CaThumbprint = $(if ($cert.State -eq 'Confirmed') { [string]$cert.Value.Thumbprint } else { & $un 'CA certificate thumbprint' })
    $ph.CaNotAfter = $(if ($cert.State -eq 'Confirmed') { ([string]$cert.Value.NotAfter).Substring(0, 10) } else { & $un 'CA certificate expiry' })
    $ph.AlgorithmSummary = $(if ($cert.State -eq 'Confirmed') { 'key ' + [string]$cert.Value.Key + ', signature ' + [string]$cert.Value.Signature } else { & $un 'CA key algorithm' })
    $crl = & $f 'ca.crl'
    $ph.CrlNextUpdate = $(if ($crl.State -eq 'Confirmed') { ([string]$crl.Value.NextUpdate).Substring(0, 10) } else { & $un 'next update of the current CRL' })
    $tp = & $f 'ca.templates'
    $ph.OnlyHereTemplates = $(if ($tp.State -eq 'Confirmed' -and @($tp.Value).Count) { (@($tp.Value)) -join ', ' } elseif ($tp.State -eq 'Confirmed') { 'none: every template here is also on another CA' } else { & $un 'templates of this CA' })
    $pm = & $f 'ca.policymodule'; $em = & $f 'ca.exitmodules'
    $ph.Modules = $(if ($pm.State -eq 'Confirmed' -and $em.State -eq 'Confirmed') { @(@([string]$pm.Value) + @($em.Value) | Where-Object { $_ -and $_ -notmatch '^CertificateAuthority_MicrosoftDefault\.(Policy|Exit)$' }) -join ', ' } else { & $un 'policy and exit modules (not read)' })
    $addr = @($Facts.Addresses)
    $al = @($addr | Where-Object { $_.Class -eq 'Alias' } | ForEach-Object { $_.Host } | Where-Object { $_ } | Sort-Object -Unique)
    $ph.Aliases = $(if ($al.Count) { $al -join ', ' } else { 'none' })
    $hn = @($addr | Where-Object { $_.Class -in @('HostName', 'HostAddress', 'DirectoryHostPath') })
    $ph.HostNamedAddresses = $(if ($hn.Count) { (@($hn | ForEach-Object { $_.Url })) -join ' ; ' } else { 'none' })
    $latest = @($hn | Where-Object { $_.LatestExpiry } | Sort-Object LatestExpiry -Descending)[0]
    $ph.LatestExpiry = $(if ($null -ne $latest) { $latest.LatestExpiry.Substring(0, 10) + $(if ($latest.LatestExpiryState -eq 'Inferred') { ' (upper bound)' } else { '' }) } else { & $un 'latest expiry of the certificates that carry these addresses' })
    $per = & $f 'ca.periods'; $pub = & $f 'ca.publication'
    $ph.ConfigSummary = $(if ($per.State -eq 'Confirmed') { 'validity {0}; base CRL {1}; delta CRL {2}' -f [string]$per.Value.Validity, [string]$per.Value.Crl, [string]$per.Value.DeltaCrl } else { & $un ('the CA''s periods (' + $(if ($per.Right) { 'needs ' + $per.Right } else { $per.Reason }) + ')') })
    # LAB-9: the usual CRL periods as the CA stores them ("1 Weeks"): the number goes into the command that sets them back.
    $pn = { param($n, $ask) $m = [regex]::Match($(if ($per.State -eq 'Confirmed') { [string](Get-MspkiMigrationProp $per.Value $n) } else { '' }), '^\s*(\d+)\s+([A-Za-z]+)'); if ($m.Success) { @($m.Groups[1].Value, $m.Groups[2].Value.ToLowerInvariant()) } else { @($ask, 'periods (days, weeks or months, as in the settings written down before)') } }
    $x = & $pn 'Crl' '<USUAL PERIOD UNITS>'; $ph.CrlUnits = $x[0]; $ph.CrlUnitName = $x[1]; $ph.DeltaUnits = (& $pn 'DeltaCrl' '<USUAL DELTA PERIOD UNITS>')[0]
    $ph.TargetShort = $(if ($TargetHost) { (Get-MspkiMigrationShortName $TargetHost).ToUpperInvariant() } else { '<NEW SERVER NAME>' })
    # The folders on the CA's own disks that it publishes to (the CertEnroll folder comes with the role): they must exist before it starts.
    $fold = @($(if ($pub.State -eq 'Confirmed') { @(Get-MspkiMigrationProp $pub.Value 'Crl') + @(Get-MspkiMigrationProp $pub.Value 'CaCert') } else { @() }) | ForEach-Object { $m = [regex]::Match([string]$_, '^\d+:([A-Za-z]:\\.+)\\[^\\]+$'); if ($m.Success -and $m.Groups[1].Value -notmatch '(?i)\\System32\\[^\\]+\\CertEnroll\\?$') { $m.Groups[1].Value.TrimEnd('\') } } | Sort-Object -Unique)
    $ph.MakeFolders = (@($fold | ForEach-Object { ([string]$kb.Snippets.MakeFolder).Replace('{Folder}', (ConvertTo-MspkiMigrationQuotedValue -Value $_)) })) -join ''
    $cp = & $f 'ca.capolicy'
    $ph.CaPolicySummary = $(if ($cp.State -eq 'Confirmed' -and [bool]$cp.Value.Present) { 'This run found it: ' + [string]$cp.Value.Path + '.' } else { '' })
    $db = & $f 'ca.database'
    $ph.DbSummary = $(if ($db.State -eq 'Confirmed') { 'database {0} ({1:N0} bytes), logs {2} ({3:N0} bytes)' -f [string]$db.Value.DatabaseDirectory, [double]$db.Value.DatabaseBytes, [string]$db.Value.LogDirectory, [double]$db.Value.LogBytes } else { & $un ('database and log size (' + $(if ($db.Right) { 'needs ' + $db.Right } else { $db.Reason }) + ')') })
    $ph.Consumers = ((@($kb.Consumers)) -join '; ')
    $ph.NetworkNote = [string]$kb.NetworkNote
    $ph.RootCdpContainer = $(if ($Facts.CdpContainer) { [string]$Facts.CdpContainer } else { & $un 'CDP container name of the root (no directory CDP address was found)' })
    # DAY-3 D71: the coexistence items of MR-01, per case, with their end dates.
    $ph.SourceLabel = $(if ($src) { ($src.Split('.')[0]).ToLowerInvariant() } else { & $un 'host name of the source' })
    $coex = @(@($Rules | Where-Object { $_.Rule -eq 'MR-01' }) | ForEach-Object { @($_.Coexistence) } | Where-Object { $null -ne $_ })
    $untilOf = { param($items) $d = @($items | Where-Object { $_.UntilState -ne 'Unresolved' } | Sort-Object Until -Descending)[0]; if ($null -eq $d) { & $un 'latest expiry of the certificates that carry it' } else { $d.Until + $(if ($d.UntilState -eq 'Inferred') { ' (upper bound: the CA certificate''s expiry)' } else { '' }) } }
    $ph.CoexistenceList = $(if ($coex.Count) { (@($coex | ForEach-Object { [Uri]::UnescapeDataString(([string]$_.Url -split '\?')[0]) + ': ' + ([string]$_.Remedy).TrimEnd('.') })) -join ' | ' } else { 'none' })
    $dir = @($coex | Where-Object { $_.Case -eq 'Directory' })
    $containers = @($dir | ForEach-Object { $_.Where } | Where-Object { $_ } | Sort-Object -Unique)
    $ph.CoexDirectoryContainer = $(if ($containers.Count) { (@($containers | ForEach-Object { 'CN=' + $_ + ',CN=CDP,CN=Public Key Services,CN=Services,<CONFIGURATION PARTITION>' })) -join ' ; ' } else { & $un 'old directory location' })
    $ph.CoexDirectoryUntil = & $untilOf $dir
    # The publication-only entry (D71): the old host container written literally instead of %2; the command words are in the runbook data.
    $ph.CoexDirectoryAdd = $(if ($containers.Count) { (@($containers | ForEach-Object { 'Add-CACrlDistributionPoint -Uri "ldap:///CN=%7%8,CN=' + (ConvertTo-MspkiMigrationQuotedValue -Value $_) + ',CN=CDP,CN=Public Key Services,CN=Services,%6%10" -PublishToServer -PublishDeltaToServer -Force' })) -join ' ; ' } else { & $un 'old directory location' })
    # The right the target needs there (LAB-9): written as a command, one per container.
    $ph.CoexDirectoryGrant = $(if ($containers.Count) { (@($containers | ForEach-Object { ([string]$kb.Snippets.DirectoryGrant).Replace('{Container}', (ConvertTo-MspkiMigrationQuotedValue -Value $_)).Replace('{Domain}', [string]$ph.Domain).Replace('{TargetShort}', [string]$ph.TargetShort) })) -join ' ; ' } else { & $un 'old directory location' })
    $ph.CoexDirectoryRemove = $(if ($containers.Count) { (@($containers | ForEach-Object { 'Remove-CACrlDistributionPoint -Uri "ldap:///CN=%7%8,CN=' + (ConvertTo-MspkiMigrationQuotedValue -Value $_) + ',CN=CDP,CN=Public Key Services,CN=Services,%6%10" -Force' })) -join ' ; ' } else { & $un 'old directory location' })
    $ph.CoexDirectoryKeep = $(if ($containers.Count) { '. Keep its CDP host container ' + ((@($containers | ForEach-Object { 'CN=' + $_ + ',CN=CDP' })) -join ', ') + ' until ' + $ph.CoexDirectoryUntil + ': the new CA publishes there for the old certificates, and step D-04 removes it after that date' } else { ', and its CDP host container CN=' + [string]$ph.SourceShort + ',CN=CDP when it is empty' })
    $nm = @($coex | Where-Object { $_.Case -eq 'Name' })
    $ph.CoexNames = $(if ($nm.Count) { (@($nm | ForEach-Object { $_.Where } | Sort-Object -Unique)) -join ', ' } else { & $un 'old host name' })
    $ph.CoexNameUntil = & $untilOf $nm
    $ad = @($coex | Where-Object { $_.Case -eq 'Address' })
    $ph.CoexAddresses = $(if ($ad.Count) { (@($ad | ForEach-Object { $_.Where } | Sort-Object -Unique)) -join ', ' } else { & $un 'old IP address' })
    $ph.CoexAddressUntil = & $untilOf $ad
    # MIG-2 (DAY-3): the values of the role steps, from the role facts only.
    $ph.PlanSubject = $(if ([string]$Facts.CA) { [string]$Facts.CA } elseif ($src) { $src } else { & $un 'server' })
    $roleList = @($(if ($null -ne $RoleFacts) { @($RoleFacts.RoleNames) } else { @() }))
    $ph.RoleList = $(if ($roleList.Count) { (@($roleList | ForEach-Object { Get-MspkiMigrationWord -Kind Role -Value $_ })) -join ', ' } else { 'none found' })
    $ph.CesCepUrls = $(if ($null -ne $RoleFacts) { $u = @($RoleFacts.Roles | Where-Object { $_.Role -in @('CES', 'CEP') } | ForEach-Object { @($_.Urls) } | Where-Object { $_ }); if ($u.Count) { $u -join ' ; ' } else { & $un 'the CEP and CES addresses (read IIS on the server)' } } else { & $un 'the CEP and CES addresses' })
    $oc = $(if ($null -ne $RoleFacts) { $RoleFacts.Ocsp } else { $null })
    $ph.OcspConfigs = $(if ($null -ne $oc -and $oc.State -eq 'Confirmed' -and @($oc.Configs).Count) { (@($oc.Configs | ForEach-Object { '{0} (CA {1}, template {2})' -f $_.Name, $_.CAConfig, $_.SigningTemplate })) -join ' ; ' } elseif ($null -ne $oc) { & $un ('the revocation configurations: ' + ([string]$oc.Why).TrimEnd('.')) } else { & $un 'the revocation configurations' })
    $ph.OcspTemplates = $(if ($null -ne $oc -and $oc.State -eq 'Confirmed' -and @($oc.Configs | Where-Object { $_.SigningTemplate }).Count) { (@($oc.Configs | ForEach-Object { $_.SigningTemplate } | Where-Object { $_ } | Sort-Object -Unique)) -join ', ' } else { & $un 'the OCSP signing template' })
    $nd = $(if ($null -ne $RoleFacts) { $RoleFacts.Ndes } else { $null })
    $acc = @($(if ($null -ne $nd) { @($nd.Accounts) } else { @() }))
    $ph.NdesAccounts = $(if ($acc.Count) { (@($acc | ForEach-Object { $_.Name })) -join ', ' } else { & $un 'the NDES service account (no account in the directory names this host in an SPN)' })
    $ph.NdesAccountsFirst = $(if ($acc.Count) { [string]$acc[0].Name } else { & $un 'NDES service account' })
    $ph.NdesSpns = $(if ($acc.Count) { (@($acc | ForEach-Object { @($_.Spns) })) -join ', ' } else { & $un 'its SPNs' })
    $ph.NdesRa = $(if ($null -ne $nd -and @($nd.RaCertificates).Count) { (@($nd.RaCertificates | ForEach-Object { '{0} ({1})' -f $_.Thumbprint, $_.Template })) -join ', ' } else { & $un 'the RA certificates' })
    $shl = @($(if ($null -ne $RoleFacts) { @($RoleFacts.Shares) } else { @() }))
    $ph.ShareList = $(if ($shl.Count) { (@($shl | ForEach-Object { '\\{0}\{1}' -f $_.Host, $_.Share })) -join ', ' } else { 'none named by the CA' })
    # LAB-7 (MR-21): the services on other servers that work with this CA, and the CA that the services on this server work with.
    $dep = @($(if ($null -ne $RoleFacts -and [string]$Facts.CA) { @($RoleFacts.Dependents | Where-Object { $_ -and [string]$_.CA -ieq [string]$Facts.CA }) } else { @() }))
    $ph.DepList = $(if ($dep.Count) { (@($dep | ForEach-Object { '{0} on {1}' -f (Get-MspkiMigrationWord -Kind Role -Value $_.Role), $_.Host })) -join '; ' } else { 'none found' })
    $ph.DepHosts = $(if ($dep.Count) { (@($dep | ForEach-Object { $_.Host } | Sort-Object -Unique)) -join ', ' } else { 'none found' })
    foreach ($r in @('CES', 'NDES', 'OCSP', 'WebEnrollment')) { $x = @($dep | Where-Object { $_.Role -eq $r }); $ph[('Dep' + $r + 'Hosts')] = $(if ($x.Count) { (@($x | ForEach-Object { $_.Host } | Sort-Object -Unique)) -join ', ' } else { 'none found' }) }
    $x = @($dep | Where-Object { $_.Role -eq 'CES' } | ForEach-Object { @($_.Modes) } | Where-Object { $_ } | Select-Object -Unique)
    $ph.DepCesModes = $(if ($x.Count) { $x -join '; ' } else { & $un 'the authentication types of the CES addresses' })
    $ph.NewConfig = $(if ([string]$Facts.CA) { [string]$ph.TargetHost + '\' + [string]$Facts.CA } else { & $un 'configuration string' })
    $used = @($(if ($null -ne $RoleFacts) { @($RoleFacts.UsedCAs) } else { @() }))
    # On a server that is also the CA the services work with, that CA has moved to the target by then. Several CAs: the reader fills it in per CA.
    $x = @($used | Where-Object { [string]$_.Name -ine [string]$Facts.CA } | ForEach-Object { [string]$_.Name })
    $ph.OtherCaNote = $(if ($x.Count) { ' On this server they belong to another CA: ' + ($x -join ', ') + '. Moving this CA does not break them; move them only when the server itself is to be emptied.' } else { '' })
    $ph.RoleConfig = $(if ($used.Count -eq 1 -and [string]$used[0].Name -ieq [string]$Facts.CA) { $ph.NewConfig } elseif ($used.Count -eq 1) { [string]$used[0].Config } else { '<CA CONFIGURATION STRING>' })
    $x = @($used | ForEach-Object { @($_.CesModes) } | Where-Object { $_ } | Select-Object -Unique)
    $ph.CesModes = $(if ($x.Count) { $x -join '; ' } else { & $un 'the authentication types (read IIS on the server)' })
    $x = @($(if ($null -ne $RoleFacts) { @($RoleFacts.Roles | Where-Object { $_.Role -in @('CES', 'CEP') } | ForEach-Object { @($_.Urls) }) } else { @() }) | ForEach-Object { try { ([Uri][string]$_).Host } catch { '' } } | Where-Object { $_ } | Sort-Object -Unique)
    $ph.ServiceNames = $(if ($x.Count) { $x -join ', ' } else { & $un 'the host name in the CEP and CES addresses' })
    $x = @($roleList | Where-Object { $kb.RoleRemoval.ContainsKey([string]$_) } | ForEach-Object { [string]$kb.RoleRemoval[[string]$_] })
    $ph.RoleRemoval = $(if ($x.Count) { $x -join ' ; ' } else { & $un 'the roles on this server' })
    $wp = @($(if ($null -ne $RoleFacts) { @($RoleFacts.Roles | Where-Object { $_.Role -eq 'WebPublishing' } | ForEach-Object { @($_.Urls) }) } else { @() }) | ForEach-Object { try { ([Uri][string]$_).AbsolutePath -replace '/[^/]*$', '/' } catch { '' } } | Where-Object { $_ } | Sort-Object -Unique)
    # LAB-9: an alias with an address record of its own is a server of its own in the role list, but its files are on this server.
    $wp = @($wp) + @($addr | Where-Object { $_.Class -eq 'Alias' -and $_.Kind -in @('CDP', 'AIA') -and [string]$_.Url -match '^(?i)https?://' } | ForEach-Object { try { ([Uri][string]$_.Url).AbsolutePath -replace '/[^/]*$', '/' } catch { '' } } | Where-Object { $_ })
    $wp = @($wp | Sort-Object -Unique)
    $ph.WebPaths = $(if ($wp.Count) { $wp -join ', ' } else { & $un 'the web paths of the CRLs and CA certificates' })
    return $ph
}

function ConvertTo-MspkiMigrationQuotedValue([string]$Value, [switch]$Native) {
    # A value for the inside of a double-quoted PowerShell string: a dollar sign, a backtick and every kind of double quote stay what they
    # are. A program (not a cmdlet) reads a double quote inside a value only with a backslash before it.
    $t = [regex]::Replace($Value, '[`$"\u201C\u201D\u201E]', '`$0')
    if ($Native) { $t = $t.Replace('`"', '\`"') }
    return $t
}

function Expand-MspkiMigrationText([string]$Text, [hashtable]$Values, [switch]$Command) {
    # -Command: a value inside double quotes goes in as one safe value, whatever it holds (a CA name may hold a quote or a dollar sign).
    if (-not $Text) { return '' }
    return ([regex]::Replace($Text, '\{([A-Za-z]+)\}', {
                param($m) $k = $m.Groups[1].Value
                if (-not $Values.ContainsKey($k)) { return $m.Value }
                $v = [string]$Values[$k]
                if (-not $Command) { return $v }
                $before = $Text.Substring(0, $m.Index)
                if (([regex]::Matches($before, '(?<!`)"').Count % 2) -eq 0) { return $v }
                return (ConvertTo-MspkiMigrationQuotedValue -Value $v -Native:((($before -split ' ; ')[-1]).Trim() -match '^[a-z]\w*(\.exe)?(?![-\w])'))
            }))
}

function New-MspkiMigrationRunbook {
    <#
    .SYNOPSIS
    The CA-role runbook of the scenario "Replace a server" (seven phases, design section 10). Each step: number, machine, account and
    context, the right it needs with its least-privilege alternative and source, what, why, the command (documentation only), the expected
    result, how to check it and its rollback point. Steps whose rule does not apply are left out. Opens with "Before you start, you'll need:".
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Subject, [Parameter(Mandatory = $true)]$Facts, [Parameter(Mandatory = $true)][object[]]$Rules, [string]$TargetHost = '', [string]$TargetOS = '', $RoleFacts = $null, [switch]$RoleOnly)
    $kb = Get-MspkiMigrationKnowledge
    $ph = Get-MspkiMigrationPlaceholder -Subject $Subject -Facts $Facts -Rules $Rules -TargetHost $TargetHost -TargetOS $TargetOS -RoleFacts $RoleFacts
    # MIG-2: the roles on the server other than the CA; a step's Scope is CA (the default), Role or Any. A server with no CA gets Role and Any.
    $roles = @($(if ($null -ne $RoleFacts) { @($RoleFacts.RoleNames | Where-Object { $_ -ne 'CA' }) } else { @() }))
    $off = [bool]$Facts.Offline
    $ruleOn = @{}; $ruleCase = @{}
    foreach ($r in $Rules) { if ($r.Result -in @('Blocker', 'Prerequisite', 'Risk')) { $ruleOn[[string]$r.Rule] = $true; foreach ($c in @($r.Cases)) { if ($c) { $ruleCase[([string]$r.Rule + '/' + [string]$c)] = $true } } } }
    $phaseOrder = @{}; $i = 0; foreach ($p in @($kb.Phases)) { $phaseOrder[[string]$p.Id] = $i; $i++ }
    $machineText = @{
        Source = $(if ($off) { 'The offline root (' + $ph.CAName + '), off the network' } else { [string]$Subject.Host + ' (the source)' })
        Target = $(if ($ph.TargetHost -like '<*') { $ph.TargetHost + ' (the target)' } else { $ph.TargetHost + ' (the target, planned)' })
        Management = 'A domain-joined management computer'
        Dns = 'A DNS server of the zone that holds the alias (or DNS Manager)'
        Client = 'A domain-joined client computer'
        # LAB-7 (MR-21): servers other than the source and the target that need a change.
        CesHost = [string]$ph.DepCESHosts; NdesHost = [string]$ph.DepNDESHosts; OcspHost = [string]$ph.DepOCSPHosts; WebHost = [string]$ph.DepWebEnrollmentHosts; Dependents = [string]$ph.DepHosts
    }
    $steps = New-Object System.Collections.ArrayList
    $n = 0
    # Sort-Object is not stable in Windows PowerShell 5.1: order by phase, then by the position in the data file. On a server without a CA the
    # steps that move its names and addresses (AfterRoles) come after its roles run on the target, so there is no gap in service.
    $tmp = New-Object System.Collections.ArrayList; $pos = 0
    foreach ($s in @($kb.Steps)) { [void]$tmp.Add([pscustomobject]@{ S = $s; P = [int]$phaseOrder[[string]$s.Phase]; L = [int]($RoleOnly -and [bool]$s.AfterRoles); I = $pos }); $pos++ }
    $ordered = @($tmp | Sort-Object P, L, I | ForEach-Object { $_.S })
    foreach ($s in $ordered) {
        $w = [string]$s.When
        $scope = $(if ($s.ContainsKey('Scope')) { [string]$s.Scope } else { 'CA' })
        if ($RoleOnly -and $scope -eq 'CA') { continue }
        # 'Rule:MR-nn/<Case>' (DAY-3 D71): only when the rule applies with that case (MR-01: Directory, Name, Address).
        $on = switch -regex ($w) { '^Always$' { $true } '^Enterprise$' { -not $off } '^Online$' { -not $off } '^Offline$' { $off } '^Rule:(MR-\d+)$' { $ruleOn.ContainsKey($Matches[1]) } '^Rule:(MR-\d+/\w+)$' { $ruleCase.ContainsKey($Matches[1]) } '^WebFiles$' { ($roles -contains 'WebPublishing' -or $ruleCase.ContainsKey('MR-02/Files')); break } '^Role:Any$' { $roles.Count -gt 0; break } '^Role:Any/NoCA$' { ($roles.Count -gt 0 -and [bool]$RoleOnly); break } '^Role:Services/NoCA$' { ([bool]$RoleOnly -and @($roles | Where-Object { $_ -ne 'WebPublishing' }).Count -gt 0); break } '^Role:WebPublishing/NoCA$' { ([bool]$RoleOnly -and $roles -contains 'WebPublishing'); break } '^Role:(\w+)$' { $roles -contains $Matches[1] } '^Role:(\w+(?:/\w+)+)$' { @($Matches[1] -split '/' | Where-Object { $roles -contains $_ }).Count -gt 0 } default { $false } }
        if (-not $on) { continue }
        # FIX-5: a step only for a service account without a password (a group managed service account).
        if ([string]$s.Only -eq 'ManagedAccount' -and -not ([string]$ph.NdesAccountsFirst).EndsWith('$')) { continue }
        $n++
        # An offline root is a standalone CA with no network: its CA administrators are its local Administrators, on the old and the new
        # computer alike, so the online CA's rights (source and target local Administrators, CA Administrator) become that one right.
        $rk = @($s.Right | ForEach-Object { [string]$_ })
        if ($off) { $rk = @($rk | ForEach-Object { if ($_ -in @('LocalAdminSource', 'LocalAdminTarget', 'CaAdmin')) { 'OfflineRootAdmin' } else { $_ } } | Select-Object -Unique) }
        $rights = @($rk | ForEach-Object { $r = $kb.Rights[[string]$_]; [pscustomobject][ordered]@{ Key = [string]$_; Right = [string]$r.Name; Where = [string]$r.Where; LeastPrivilege = [string]$r.LeastPrivilege; Source = [string]$r.Source; Verified = [string]$r.Verified } })
        $cmd = Expand-MspkiMigrationText ([string]$(if ($s.ContainsKey('CommandManagedAccount') -and ([string]$ph.NdesAccountsFirst).EndsWith('$')) { $s.CommandManagedAccount } else { $s.Command })) $ph -Command
        $all = @((Expand-MspkiMigrationText ([string]$s.What) $ph), (Expand-MspkiMigrationText ([string]$s.Why) $ph), $cmd, (Expand-MspkiMigrationText ([string]$s.Expected) $ph), (Expand-MspkiMigrationText ([string]$s.Check) $ph), (Expand-MspkiMigrationText ([string]$s.ByHand) $ph))
        [void]$steps.Add([pscustomobject][ordered]@{
                Number = $n; Id = [string]$s.Id; Phase = [string]$s.Phase; When = $w
                Machine = [string]$s.Machine; MachineText = [string]$machineText[[string]$s.Machine]
                Account = ((@($rights | ForEach-Object { $r = $_; if (@($rights | Where-Object { $_.Right -eq $r.Right }).Count -gt 1) { $r.Right + ' on ' + $r.Where } else { $r.Right } })) -join ' + '); Context = [string]$s.Context; Rights = $rights
                What = $all[0]; Why = $all[1]; Command = $cmd; ByHand = $all[5]; Expected = $all[3]; Check = $all[4]; RollbackPoint = (Expand-MspkiMigrationText ([string]$s.Rollback) $ph)
                Touches = @($s.Touches); Unresolved = (@($all | Where-Object { $_ -match '<UNRESOLVED:' }).Count -gt 0)
            })
    }
    # Rollback references name step numbers once they are known.
    $num = @{}; foreach ($s in $steps) { $num[$s.Id] = $s.Number }
    foreach ($s in $steps) {
        foreach ($p in 'What', 'Why', 'Command', 'ByHand', 'Expected', 'Check', 'RollbackPoint') {
            # C4-12: {if:<step>|text|other text}: the first when this plan has the step, the other when it has not.
            $s.$p = [regex]::Replace([string]$s.$p, '\{if:([PSCXVRD]-\d\d)\|([^|{}]*)\|([^|{}]*)\}', { param($m) if ($num.ContainsKey($m.Groups[1].Value)) { $m.Groups[2].Value } else { $m.Groups[3].Value } })
            if ($p -eq 'Command') { continue }
            $s.$p = [regex]::Replace([string]$s.$p, '\b(step )?([PSCXVRD]-\d\d)\b', { param($m) $id = $m.Groups[2].Value; if ($num.ContainsKey($id)) { $m.Groups[1].Value + $id + ' (#' + $num[$id] + ')' } else { $m.Value } })
        }
    }
    # "Before you start, you'll need:" every right and machine the included steps name.
    $need = [ordered]@{}
    foreach ($s in $steps) { foreach ($r in $s.Rights) { $k = $r.Key; if (-not $need.Contains($k)) { $need[$k] = [pscustomobject][ordered]@{ Right = $r.Right; Where = $r.Where; LeastPrivilege = $r.LeastPrivilege; Source = $r.Source; Verified = $r.Verified; Steps = New-Object System.Collections.ArrayList } }; [void]$need[$k].Steps.Add($s.Number) } }
    $machines = @($steps | ForEach-Object { $_.MachineText } | Select-Object -Unique)
    $needList = @($need.Keys | ForEach-Object { $x = $need[$_]; [pscustomobject][ordered]@{ Right = $x.Right; Where = $x.Where; LeastPrivilege = $x.LeastPrivilege; Source = $x.Source; Verified = $x.Verified; Steps = @($x.Steps) } })
    return [pscustomobject][ordered]@{
        Scenario = 'Replace a server'; Role = 'CA'; BeforeYouStart = [pscustomobject][ordered]@{ Title = 'Before you start, you''ll need:'; Rights = $needList; Machines = $machines }
        Phases = @($kb.Phases | ForEach-Object { $phid = [string]$_.Id; [pscustomobject][ordered]@{ Id = $phid; Title = [string]$_.Title; What = $(if ($RoleOnly -and [string]$_.WhatNoCA) { [string]$_.WhatNoCA } else { [string]$_.What }); Steps = @($steps | Where-Object { $_.Phase -eq $phid } | ForEach-Object { $_.Number }) } })
        Steps = @($steps)
        Placeholders = $ph
        Note = 'The commands are documentation: read each one, then run it yourself on the machine and as the account named. This product never runs them.'
    }
}

function Get-MspkiMigrationView {
    <#
    .SYNOPSIS
    The data model of the Discovery Map's Migration view (owner decision of NIGHT-2): the same node ids as the entity graph where a node
    exists there, the states Now, During cutover and After, numbered cutover-order badges, blockers marked, the evidence state of each node
    and edge, the evidence and runbook steps of each node, the step sequence beside the map, and a deterministic 2D layout (columns by kind,
    rows by sorted id). Data only: the window draws it in a later GUI session.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Subject, [Parameter(Mandatory = $true)]$Facts, [Parameter(Mandatory = $true)][object[]]$Rules, [Parameter(Mandatory = $true)]$Runbook, $Graph = $null, $RoleFacts = $null, [switch]$RoleOnly)
    $nodes = [ordered]@{}; $edges = New-Object System.Collections.ArrayList
    $off = [bool]$Facts.Offline
    $caFact = Get-MspkiMigrationFactValue $Facts 'ca.config'
    $caId = $(if ($caFact.State -eq 'Confirmed') { 'ca:' + ([string]$caFact.Value).ToLowerInvariant() } else { 'ca:' + ([string]$Facts.CA).ToLowerInvariant() })
    if ($off) { $caId = 'offlineroot:' + ([string]$Facts.CA).ToLowerInvariant() }
    $srcId = $(if ($Subject.Host) { 'host:' + ([string]$Subject.Host).ToLowerInvariant() } else { 'mig:source:' + ([string]$Facts.CA).ToLowerInvariant() })
    $addNode = { param($id, $kind, $label, $state, $now, $during, $after, $ev)
        if (-not $nodes.Contains($id)) { $nodes[$id] = [pscustomobject][ordered]@{ Id = $id; Kind = $kind; Label = $label; Evidence = $state; States = [pscustomobject][ordered]@{ Now = $now; During = $during; After = $after }; Badge = $null; Blocker = $false; Rules = New-Object System.Collections.ArrayList; Steps = New-Object System.Collections.ArrayList; EvidenceLines = New-Object System.Collections.ArrayList; X = 0; Y = 0 } }
        foreach ($l in @($ev)) { if ($l) { [void]$nodes[$id].EvidenceLines.Add([string]$l) } }
    }
    $addEdge = { param($from, $to, $type, $state, $during)
        [void]$edges.Add([pscustomobject][ordered]@{ Id = ('{0}|{1}|{2}' -f $from, $type, $to); From = $from; To = $to; Type = $type; Evidence = $state; During = $during })
    }
    $ph = $Runbook.Placeholders
    & $addNode $srcId 'Server' $(if ($Subject.Host) { [string]$Subject.Host } else { [string]$Facts.CA + ' (offline root computer)' }) $(if ($Subject.Host) { 'Confirmed' } else { 'NotApplicable' }) 'Runs the CA' 'CA stopped; kept intact and off' 'Off until validation passes, then decommissioned' @($(if ($Subject.Host) { 'Host of the CA (AD: Enrollment Services)' } else { 'An offline root has no host name in the directory.' }))
    & $addNode 'mig:target' 'Server' ([string]$ph.TargetHost) 'Unresolved' 'Not built' $(if ($RoleOnly) { 'Roles installed and configured' } else { 'CA configured with the existing key' }) $(if ($RoleOnly) { 'Runs the roles' } else { 'Runs the CA' }) @('Planned target: not verified by this tool.')
    $cert = Get-MspkiMigrationFactValue $Facts 'ca.cert'; $db = Get-MspkiMigrationFactValue $Facts 'ca.database'
    if (-not $RoleOnly) {
    & $addNode $caId 'CA' ([string]$Facts.CA) 'Confirmed' ('On ' + [string]$ph.SourceHost) 'Stopped while the key and database move' ('On ' + [string]$ph.TargetHost) @('Same CA name and key on the target (one key, one place).')
    & $addNode ('mig:key:' + ([string]$Facts.CA).ToLowerInvariant()) 'Key' ('Key of ' + [string]$Facts.CA) $cert.State ('On ' + [string]$ph.SourceHost) 'In the backup (password protected)' ('On ' + [string]$ph.TargetHost + '; the source copy destroyed') @($(if ($cert.State -eq 'Confirmed') { 'Certificate ' + [string]$cert.Value.Thumbprint + ', ' + [string]$cert.Value.Key } else { $cert.Reason }))
    & $addNode ('mig:db:' + ([string]$Facts.CA).ToLowerInvariant()) 'Database' ('Database of ' + [string]$Facts.CA) $db.State ('On ' + [string]$ph.SourceHost) 'In the backup' ('On ' + [string]$ph.TargetHost) @($(if ($db.State -eq 'Confirmed') { [string]$ph.DbSummary } elseif ($db.Right) { 'Needs ' + $db.Right } else { $db.Reason }))
    & $addEdge $caId $srcId 'hostedOn' $(if ($Subject.Host) { 'Confirmed' } else { 'NotApplicable' }) 'moves'
    & $addEdge ('mig:key:' + ([string]$Facts.CA).ToLowerInvariant()) $caId 'signsFor' $cert.State 'moves'
    & $addEdge ('mig:db:' + ([string]$Facts.CA).ToLowerInvariant()) $caId 'databaseOf' $db.State 'moves'
    & $addEdge $caId 'mig:target' 'hostedOn' 'Unresolved' 'after cutover'
    }
    # MIG-2 (DAY-3): the other roles on the server, each a node of its own (stable id role:<role>:<host>).
    $roleNode = @{}
    foreach ($ro in @($(if ($null -ne $RoleFacts) { @($RoleFacts.Roles | Where-Object { $_.Role -ne 'CA' }) } else { @() }))) {
        $rid = 'role:' + ([string]$ro.Role).ToLowerInvariant() + ':' + ([string]$Subject.Host).ToLowerInvariant()
        $roleNode[[string]$ro.Role] = $rid
        & $addNode $rid 'Role' (Get-MspkiMigrationWord -Kind Role -Value ([string]$ro.Role)) ([string]$ro.State) ('On ' + [string]$ph.SourceHost) 'Installed on the target, then switched over' ('On ' + [string]$ph.TargetHost + ', or on its own server if separated (MR-08)') @($ro.Evidence)
        & $addEdge $rid $srcId 'hostedOn' ([string]$ro.State) 'moves'
        & $addEdge $rid 'mig:target' 'hostedOn' 'Unresolved' 'after cutover'
    }
    # DAY-3 D71: each MR-01 address is a coexistence item (its remedy, its end date, its steps), never a blocker.
    $coexOf = @{}; foreach ($c in @(@($Rules | Where-Object { $_.Rule -eq 'MR-01' }) | ForEach-Object { @($_.Coexistence) } | Where-Object { $null -ne $_ })) { $coexOf[[string]$c.Node] = $c }
    $caseSteps = @{}
    foreach ($s in @($Runbook.Steps)) { if ($s.When -match '^Rule:MR-01(/(\w+))?$') { foreach ($cs in @('Directory', 'Name', 'Address')) { if (-not $Matches[2] -or $Matches[2] -eq $cs) { if (-not $caseSteps.ContainsKey($cs)) { $caseSteps[$cs] = New-Object System.Collections.ArrayList }; [void]$caseSteps[$cs].Add($s.Number) } } } }
    $coexList = New-Object System.Collections.ArrayList
    foreach ($a in @($Facts.Addresses)) {
        $cx = $(if ($coexOf.ContainsKey([string]$a.Id)) { $coexOf[[string]$a.Id] } else { $null })
        $moves = $(switch ($a.Class) { 'Alias' { 'Moves with the alias' } 'HostName' { 'Keeps answering: the old name becomes an alias of the target' } 'HostAddress' { 'Keeps answering: the target takes the old address over' } 'DirectoryHostPath' { 'Keeps being published: the new CA also publishes there' } default { 'Unchanged' } })
        $after = $(if ($null -ne $cx) { 'Coexistence until ' + $cx.Until + ', then removed' } elseif ($a.Class -in @('HostName', 'HostAddress', 'DirectoryHostPath')) { 'Kept alive until ' + $(if ($a.LatestExpiry) { $a.LatestExpiry.Substring(0, 10) } else { 'the latest expiry' }) } else { 'Unchanged' })
        & $addNode $a.Id 'Address' $a.Url $a.ClassState (Get-MspkiMigrationWord -Kind Address -Value $a.Class) $moves $after @($a.ClassDetail, $(if ($a.LatestExpiry) { 'Live in certificates until ' + $a.LatestExpiry.Substring(0, 10) + ' (' + (Get-MspkiMigrationWord -Kind Until -Value $a.LatestExpiryState) + ')' } else { $a.LatestExpiryWhy }), $(if ($null -ne $cx) { 'Remedy: ' + $cx.Remedy } else { '' }))
        & $addEdge $a.Id $caId 'publishedFor' $(if ($a.Configured -or @($a.CarriedBy).Count) { 'Confirmed' } else { 'Inferred' }) 'stays'
        if ($null -ne $cx) {
            $st = @($(if ($caseSteps.ContainsKey($cx.Case)) { @($caseSteps[$cx.Case]) } else { @() }) | Sort-Object)
            $item = [pscustomobject][ordered]@{ Node = [string]$a.Id; Url = [string]$a.Url; Case = [string]$cx.Case; Until = [string]$cx.Until; UntilState = [string]$cx.UntilState; Remedy = [string]$cx.Remedy; Steps = $st }
            [void]$coexList.Add($item)
            $nodes[$a.Id] | Add-Member -NotePropertyName Coexistence -NotePropertyValue ([pscustomobject][ordered]@{ Case = $item.Case; Until = $item.Until; UntilState = $item.UntilState; Remedy = $item.Remedy; Steps = $st }) -Force
            & $addEdge $a.Id 'mig:target' $(if ($cx.Case -eq 'Directory') { 'coexistencePublishedBy' } else { 'coexistenceServedBy' }) 'Inferred' ('until ' + $cx.Until)
        }
        if ($a.Class -eq 'Alias' -and $a.Host) {
            $hid = 'host:' + ([string]$a.Host).ToLowerInvariant()
            & $addNode $hid 'Alias' ([string]$a.Host) $a.ClassState ('Points at ' + [string]$ph.SourceHost) ('Re-pointed at ' + [string]$ph.TargetHost) ('Points at ' + [string]$ph.TargetHost) @($a.ClassDetail)
            & $addEdge $a.Id $hid 'servedVia' 'Confirmed' 'stays'
            & $addEdge $hid $srcId 'resolvesTo' $a.ClassState 'moves to the target'
        }
        elseif ($a.Class -in @('HostName', 'HostAddress')) { & $addEdge $a.Id $srcId 'servedBy' $a.ClassState 'until the cutover; then the target (coexistence)' }
    }
    # LAB-7 (MR-21): the services on other servers that work with this CA, each a node of its own.
    $depNode = @{}
    if (-not $RoleOnly) {
        foreach ($d in @($(if ($null -ne $RoleFacts) { @($RoleFacts.Dependents | Where-Object { $_ -and [string]$_.CA -ieq [string]$Facts.CA }) } else { @() }))) {
            $rid = 'role:' + ([string]$d.Role).ToLowerInvariant() + ':' + ([string]$d.Host).ToLowerInvariant()
            if (-not $depNode.ContainsKey([string]$d.Role)) { $depNode[[string]$d.Role] = New-Object System.Collections.ArrayList }
            [void]$depNode[[string]$d.Role].Add($rid)
            & $addNode $rid 'Role' ('{0} on {1}' -f (Get-MspkiMigrationWord -Kind Role -Value ([string]$d.Role)), [string]$d.Host) ([string]$d.State) ('Works with the CA on ' + [string]$ph.SourceHost) 'Does not reach the CA until it is set to the new server' ('Works with the CA on ' + [string]$ph.TargetHost) @($d.Evidence)
            & $addEdge $rid $caId 'enrollsThrough' ([string]$d.State) 'set to the new server'
        }
    }
    $tp = Get-MspkiMigrationFactValue $Facts 'ca.templates'
    if ($tp.State -eq 'Confirmed') { foreach ($t in @($tp.Value)) { $tid = 'template:' + ([string]$t).ToLowerInvariant(); & $addNode $tid 'Template' ([string]$t) 'Confirmed' 'Enrols here only' 'No enrolment' 'Enrols on the target' @('Published by no other CA of this run'); & $addEdge $tid $caId 'enrollsThrough' 'Confirmed' 'paused' } }
    & $addNode 'mig:consumers' 'Consumers' 'Consumers outside the PKI (checklist)' 'NotApplicable' 'Not discovered' 'Check each one' 'Check each one' @('A read-only tool cannot discover them; the checklist is never complete.')
    & $addEdge 'mig:consumers' $(if ($RoleOnly) { $srcId } else { $caId }) 'dependsOn' 'NotApplicable' 'check'
    # Rules: blockers and rule ids on the nodes they concern.
    $ruleNodes = @{ 'MR-01' = @($Facts.Addresses | Where-Object { $_.Class -in @('HostName', 'HostAddress', 'DirectoryHostPath') } | ForEach-Object { $_.Id }); 'MR-02' = @($Facts.Addresses | Where-Object { $_.Class -eq 'Alias' } | ForEach-Object { 'host:' + ([string]$_.Host).ToLowerInvariant() }); 'MR-06' = @($caId); 'MR-07' = @('mig:target'); 'MR-13' = @('mig:db:' + ([string]$Facts.CA).ToLowerInvariant()); 'MR-14' = @($caId); 'MR-16' = @('mig:key:' + ([string]$Facts.CA).ToLowerInvariant(), 'mig:target'); 'MR-17' = @($caId); 'MR-18' = @($nodes.Keys | Where-Object { $_ -like 'template:*' }); 'MR-20' = @('mig:consumers')
        'MR-03' = @('mig:key:' + ([string]$Facts.CA).ToLowerInvariant()); 'MR-04' = @('mig:key:' + ([string]$Facts.CA).ToLowerInvariant()); 'MR-05' = @('mig:db:' + ([string]$Facts.CA).ToLowerInvariant()); 'MR-12' = @($caId)
        'MR-08' = @(@($srcId) + @($roleNode.Values)); 'MR-09' = @($roleNode['CES'], $roleNode['CEP']); 'MR-10' = @($roleNode['NDES']); 'MR-11' = @($roleNode['OCSP']); 'MR-15' = @($(if ($roleNode.ContainsKey('WebPublishing')) { $roleNode['WebPublishing'] } else { $srcId })) }
    $ruleNodes['MR-21'] = @($depNode.Values | ForEach-Object { @($_) })
    foreach ($r in $Rules) {
        if ($r.Result -notin @('Blocker', 'Prerequisite', 'Risk', 'NotKnown')) { continue }
        foreach ($id in @($ruleNodes[[string]$r.Rule])) { if ($id -and $nodes.Contains($id)) { [void]$nodes[$id].Rules.Add([string]$r.Rule); if ($r.Result -eq 'Blocker') { $nodes[$id].Blocker = $true } } }
    }
    # Steps touching each node, and the cutover-order badge (the first cutover step that touches it).
    $touch = @{
        Source = @($srcId); Target = @('mig:target'); CA = @($caId); Key = @('mig:key:' + ([string]$Facts.CA).ToLowerInvariant()); Database = @('mig:db:' + ([string]$Facts.CA).ToLowerInvariant())
        CRL = @($caId) + @($Facts.Addresses | Where-Object { $_.Kind -eq 'CDP' } | ForEach-Object { $_.Id }); Templates = @($nodes.Keys | Where-Object { $_ -like 'template:*' }); Alias = @($nodes.Keys | Where-Object { $nodes[$_].Kind -eq 'Alias' })
        HostAddress = @($Facts.Addresses | Where-Object { $_.Class -in @('HostName', 'HostAddress', 'DirectoryHostPath') } | ForEach-Object { $_.Id }); ADObjects = @($caId); Consumers = @('mig:consumers'); Network = @('mig:consumers'); Subject = @($srcId, $caId)
    }
    foreach ($k in @($roleNode.Keys)) { $touch[('Role:' + $k)] = @($roleNode[$k]) }
    $touch['Role:Any'] = @($roleNode.Values)
    foreach ($k in @($depNode.Keys)) { $touch[('Dependent:' + $k)] = @($depNode[$k]) }
    $touch['Dependents'] = @($depNode.Values | ForEach-Object { @($_) })
    foreach ($s in @($Runbook.Steps)) {
        foreach ($t in @($s.Touches)) { foreach ($id in @($touch[[string]$t])) { if ($id -and $nodes.Contains($id) -and -not $nodes[$id].Steps.Contains($s.Number)) { [void]$nodes[$id].Steps.Add($s.Number) } } }
    }
    $cut = @($Runbook.Steps | Where-Object { $_.Phase -eq 'Cutover' } | Sort-Object Number)
    $order = 0; $badgeOf = @{}
    foreach ($s in $cut) { foreach ($t in @($s.Touches)) { foreach ($id in @($touch[[string]$t])) { if ($id -and $nodes.Contains($id) -and -not $badgeOf.ContainsKey($id)) { $order++; $badgeOf[$id] = $order; $nodes[$id].Badge = $order } } } }
    # Deterministic layout: a column per kind, rows by sorted id.
    $cols = @{ Server = 0; CA = 1; Key = 1; Database = 1; Role = 1; Address = 2; Alias = 3; Template = 4; Consumers = 4 }
    $row = @{}
    foreach ($id in @($nodes.Keys | Sort-Object @{ Expression = { $cols[$nodes[$_].Kind] } }, @{ Expression = { $nodes[$_].Kind } }, @{ Expression = { $_ } })) {
        $c = [int]$cols[$nodes[$id].Kind]; if (-not $row.ContainsKey($c)) { $row[$c] = 0 }
        $nodes[$id].X = $c * 280; $nodes[$id].Y = $row[$c] * 84; $row[$c]++
    }
    $nodeList = @($nodes.Keys | ForEach-Object { $x = $nodes[$_]; $x.Steps = @($x.Steps | Sort-Object); $x.Rules = @($x.Rules | Sort-Object -Unique); $x.EvidenceLines = @($x.EvidenceLines); $x })
    return [pscustomobject][ordered]@{
        View = 'Migration'; States = @('Now', 'During', 'After'); Layout = 'Columns by kind (server, CA/key/database/roles, addresses, aliases, templates and consumers); rows by sorted id. Deterministic, 2D.'
        Nodes = $nodeList; Edges = @($edges | Sort-Object Id); Coexistence = @($coexList | Sort-Object Node)
        Sequence = @($Runbook.Steps | ForEach-Object { $num = $_.Number; [pscustomobject][ordered]@{ Number = $num; Id = $_.Id; Phase = $_.Phase; What = $_.What; Machine = $_.MachineText; Nodes = @($nodeList | Where-Object { $_.Steps -contains $num } | ForEach-Object { $_.Id }) } })
    }
}

function New-MspkiMigrationPlan {
    <#
    .SYNOPSIS
    The migration plan for one PKI server of a run (scenario "Replace a server", CA role; NIGHT-2 MIG-1): facts with their evidence states,
    the MR rules, the verdict and complexity, the runbook and the Migration view model. Pure; never changes the exit code.
    .EXAMPLE
    New-MspkiMigrationPlan -Results $run -Server 'ca01.corp.example.test' -TargetHost 'ca02.corp.example.test'
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Results, [Parameter(Mandatory = $true)][string]$Server, [string]$TargetHost = '', [string]$TargetOS = '', [datetime]$Now = (Get-MspkiUtcNow),
        # MIG-3 (D82): the result of Import-MspkiOfflineRootEvidence, applied only to a plan for that offline root.
        [AllowNull()]$OfflineRootEvidence = $null)
    $subject = Resolve-MspkiMigrationSubject -Results $Results -Name $Server
    # FIX-5: a short name would end up in the alias and in the CA's settings. The target joins the domain of the source (step S-02), so that domain is added.
    $TargetHost = $TargetHost.Trim().TrimEnd('.'); $targetState = 'Planned: not verified by this tool'; $dot = ([string]$subject.Host).IndexOf('.')
    if ($TargetHost -and -not $TargetHost.Contains('.') -and $dot -gt 0) { $TargetHost += ([string]$subject.Host).Substring($dot); $targetState += '; the domain of the old server was added to the short name' }
    $ri = Get-MspkiMigrationProp $Results 'RunInfo'
    $plans = New-Object System.Collections.ArrayList
    $evSummary = $null
    # MIG-2 (DAY-3): the roles on the server, the same for each CA on it; a server with no CA gets one role plan.
    $roleFacts = Get-MspkiMigrationRoleFacts -Results $Results -Subject $subject -Now $Now
    $roleOnly = (@($subject.CAs).Count -eq 0)
    $units = @($(if ($roleOnly) { @('') } else { @($subject.CAs) }))
    foreach ($caName in $units) {
        if ($roleOnly) { $facts = [pscustomobject][ordered]@{ CA = ''; Offline = $false; Facts = @(); Addresses = @(); CdpContainer = '' } }
        else {
            $facts = Get-MspkiMigrationCaFacts -Results $Results -Subject $subject -CAName $caName -Now $Now
            if ($null -ne $OfflineRootEvidence) { $ap = Add-MspkiOfflineRootEvidenceFact -Evidence $OfflineRootEvidence -Subject $subject -Facts @($facts.Facts); $facts.Facts = @($ap.Facts); $evSummary = $ap.Summary }
        }
        # Addresses of other CAs that lead to this server (an OCSP or CES address, for example) are this server's too (MR-01, MR-02).
        $known = @{}; foreach ($a in @($facts.Addresses)) { $known[[string]$a.Id] = $true }
        $extra = @($roleFacts.Addresses | Where-Object { -not $known.ContainsKey([string]$_.Id) })
        if ($extra.Count) { $facts.Addresses = @(@($facts.Addresses) + $extra | Sort-Object Kind, Url) }
        $rules = @(Test-MspkiMigrationRule -Facts $facts -Now $Now -TargetHost $TargetHost -TargetOS $TargetOS -RoleOnly:$roleOnly)
        $rules = @($rules) + @(Test-MspkiMigrationRoleRule -RoleFacts $roleFacts -CaFacts $(if ($roleOnly) { $null } else { $facts }))
        $verdict = Get-MspkiMigrationVerdict -Rules $rules -Facts $facts
        $rb = New-MspkiMigrationRunbook -Subject $subject -Facts $facts -Rules $rules -TargetHost $TargetHost -TargetOS $TargetOS -RoleFacts $roleFacts -RoleOnly:$roleOnly
        $view = Get-MspkiMigrationView -Subject $subject -Facts $facts -Rules $rules -Runbook $rb -Graph (Get-MspkiMigrationProp $Results 'Graph') -RoleFacts $roleFacts -RoleOnly:$roleOnly
        [void]$plans.Add([pscustomobject][ordered]@{ CA = $caName; Roles = @($roleFacts.RoleNames); RoleFacts = $roleFacts; Facts = $facts.Facts; Addresses = $facts.Addresses; Rules = $rules; Verdict = $verdict; Runbook = $rb; View = $view })
    }
    if ($null -ne $OfflineRootEvidence -and $null -eq $evSummary) { $evSummary = (Add-MspkiOfflineRootEvidenceFact -Evidence $OfflineRootEvidence -Subject $subject -Facts @()).Summary }
    $kb = Get-MspkiMigrationKnowledge
    return [pscustomobject][ordered]@{
        Kind = 'MspkiMigrationPlan'; Version = 2; Scenario = 'Replace a server'; Slice = 'The CA role, Web Enrolment, OCSP, CEP, CES, NDES and web publishing'
        Subject = $subject; Target = [pscustomobject][ordered]@{ Host = $(if ($TargetHost) { $TargetHost } else { '<NEW SERVER>' }); OS = $(if ($TargetOS) { $TargetOS } else { '<NEW SERVER WINDOWS VERSION>' }); State = $targetState }
        BuiltAt = $Now.ToString('yyyy-MM-ddTHH:mm:ssZ'); FromRun = [pscustomobject][ordered]@{ StartedAt = [string](Get-MspkiMigrationRunStart $Results); UserContext = [string](Get-MspkiMigrationProp $ri 'UserContext'); IsAdmin = [bool](Get-MspkiMigrationProp $ri 'IsAdmin') }
        OfflineRootEvidence = $evSummary
        # C4-10: what became of the "before" file (Compare-MspkiMigrationBeforeFile); $null when none was given.
        BeforeFile = $null
        Plans = @($plans); Cards = @($kb.Cards.Keys | Sort-Object | ForEach-Object { [pscustomobject][ordered]@{ Id = $_; Title = [string]$kb.Cards[$_].Title; Text = [string]$kb.Cards[$_].Text } })
        NotCovered = @('Consumers outside the PKI (checklist, MR-20); other client networks (checklist, MR-19); folder (NTFS) permissions of the publishing paths (checklist, MR-15); whether other forests use the enrolment web services (checklist, MR-09).', 'A CA in a failover cluster is not covered: Microsoft''s guide has steps of its own for it (shared disks, the cluster resource, rights for every node), and this plan has none of them.')
        Limits = @('Read-only: nothing was changed and no command was run.', 'Migration results never change the PKI score or the exit code.', [string]$kb.NetworkNote)
    }
}
