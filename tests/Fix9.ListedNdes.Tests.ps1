# FIX-9 (owner decision L5-G3, recorded as D34 in docs/FIX-9.md): a full SCEP address the user lists (-WatchAddress) may serve as the
# reference that names a probable NDES host, only when THIS live run (a) resolves it, (b) gets valid NDES answers there (GetCACaps with a
# SCEP capability list, GetCACert with a CA certificate that is the certificate of an Enterprise CA this run found) and (c) matches the
# probable NDES host by DNS name and AD computer object. Then the finding says "Confirmed through an address you listed"; any failure keeps
# the host probable and names the step. A results file opened from disk never offers a script (D28). Hosts are example.test only.
# Nothing here contacts a network: DNS, the two SCEP requests and the directory search are mocked in the module.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force

    $script:caCert = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=example, DC=test'
    $script:otherCa = New-TestCertificate -Subject 'CN=Unknown CA, DC=other, DC=test'
    $script:ndes = 'ndes01.corp.example.test'
    $script:listed = 'https://ndes01.corp.example.test/certsrv/mscep/mscep.dll'
    # One answer as Invoke-MspkiHttpGet returns it.
    $script:http = {
        param([int]$Status, [byte[]]$Bytes = @(), [string]$Server = 'Microsoft-IIS/10.0', [string]$Url = 'https://ndes01.corp.example.test/certsrv/mscep/mscep.dll')
        [pscustomobject]@{ HttpStatus = $Status; Code = $(if ($Status -eq 200) { 'OK' } else { 'HTTP_{0}' -f $Status }); Bytes = $Bytes; Server = $Server; Url = $Url
            ContentType = $(if ($Status -eq 200) { 'application/x-x509-ca-cert' } else { 'text/html' }); Redirected = $false; ProxyMode = 'Direct (no proxy)' }
    }
    $script:capsBytes = [System.Text.Encoding]::ASCII.GetBytes("POSTPKIOperation`nSHA-256`nRenewal`n")
    $script:okProbe = { param($Cert = $script:caCert) [pscustomobject]@{ GetCACaps = (& $script:http 200 $script:capsBytes); GetCACert = (& $script:http 200 $Cert.Public.RawData); AdminAnonymous = $null } }
    $script:poolStopped = { [pscustomobject]@{ GetCACaps = (& $script:http 503 ([System.Text.Encoding]::ASCII.GetBytes('Service Unavailable')) 'Microsoft-HTTPAPI/2.0'); GetCACert = (& $script:http 503 ([System.Text.Encoding]::ASCII.GetBytes('Service Unavailable')) 'Microsoft-HTTPAPI/2.0'); AdminAnonymous = $null } }
    $script:dnsOk = [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.10'); Error = '' }
    $script:dnsFail = [pscustomobject]@{ Status = 'Fail'; StatusCode = 'DNS_FAIL'; Addresses = @(); Error = 'No such host is known' }
    $script:acctOk = [pscustomobject]@{ HostName = $script:ndes; State = 'AccountExists'; Detail = 'the global catalog on dc01.corp.example.test holds 1 computer account(s) for ndes01.corp.example.test: CN=NDES01,OU=Servers,DC=corp,DC=example,DC=test' }
    $script:acctNone = [pscustomobject]@{ HostName = $script:ndes; State = 'NoAccount'; Detail = 'the global catalog on dc01.corp.example.test was searched: no computer account' }
    $script:acctUnseen = [pscustomobject]@{ HostName = $script:ndes; State = 'NotSearched'; Detail = 'not searched: this account cannot see computer accounts in the global catalog on dc01.corp.example.test' }

    $script:target = { param([string]$Url = $script:listed) @(InModuleScope MspkiHealthCheck -Parameters @{ U = $Url } { param($U) ConvertTo-MspkiNdesListedAddress -Address @($U) })[0] }
    $script:decide = {
        param($Dns, $Probe, $Account, [string]$Probable = $script:ndes, [string[]]$Thumbs = @($script:caCert.Public.Thumbprint), [string]$Url = $script:listed)
        $t = & $script:target $Url
        InModuleScope MspkiHealthCheck -Parameters @{ T = $t; P = $Probable; D = $Dns; R = $Probe; A = $Account; H = $Thumbs } {
            param($T, $P, $D, $R, $A, $H)
            Test-MspkiNdesListedReference -Listed $T -ProbableHost $P -Dns $D -Probe $R -EnterpriseCaThumbprints $H -ComputerAccount $A
        }
    }

    # The whole NDES stage with the reads mocked: the probable host comes from the template permissions (both accounts) and, with
    # -CaDatabase, also from the CA database (an administrator). $script:probeLog records every SCEP request set the stage sent.
    $script:stage = {
        param([string[]]$Listed = @($script:listed), [scriptblock]$Probe = $script:okProbe, $Account = $script:acctOk, [string]$FailDns = '', [switch]$CaDatabase, [switch]$SkipNetwork)
        $tpl = [pscustomobject]@{ Name = 'ExampleNdesSigning' }
        $inv = [pscustomobject]@{ AdContext = [pscustomobject]@{ ForestDomains = @('corp.example.test'); Ready = $true; DomainController = 'dc01.corp.example.test' }; TemplatesRead = $true; Templates = @($tpl)
            EnterpriseCAs = @([pscustomobject]@{ Name = 'Example Issuing CA'; Config = 'ca01.corp.example.test\Example Issuing CA'; DnsHostName = ''; Templates = @('ExampleNdesSigning'); CertificateThumbprints = @($script:caCert.Public.Thumbprint); Properties = $null }) }
        $d = [pscustomobject]@{ Inventory = $inv }
        $script:probeLog = New-Object System.Collections.ArrayList
        InModuleScope MspkiHealthCheck -Parameters @{ D = $d; L = $Listed; Pr = $Probe; Ac = $Account; Fd = $FailDns; Db = [bool]$CaDatabase; Skip = [bool]$SkipNetwork; Log = $script:probeLog; Dok = $script:dnsOk; Dfail = $script:dnsFail; Host1 = $script:ndes } {
            param($D, $L, $Pr, $Ac, $Fd, $Db, $Skip, $Log, $Dok, $Dfail, $Host1)
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Reset-MspkiEntityGraph
            $script:f9 = @{ Pr = $Pr; Ac = $Ac; Fd = $Fd; Log = $Log; Dok = $Dok; Dfail = $Dfail; Db = $Db; Host1 = $Host1 }
            Mock Get-MspkiNetBiosDomainMap { @{} }
            Mock Get-MspkiNdesCaEvidence {
                if ($script:f9.Db) { return [pscustomobject]@{ Rows = @(1); Read = $true; Findings = @() } }
                $pf = New-MspkiFinding -Stage 'Discovery' -Category 'NDES' -Target 'Example Issuing CA' -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Confidence 'Confirmed' -Sources @('CA:CertificateAuthority.View') -Message 'The CA database could not be read by this account.'
                return [pscustomobject]@{ Rows = @(); Read = $false; Findings = @($pf) }
            }
            Mock Get-MspkiNdesHostCandidate {
                if (-not $script:f9.Db) { return @() }
                $cas = New-Object System.Collections.ArrayList; [void]$cas.Add('Example Issuing CA')
                return @([pscustomobject]@{ ShortName = 'NDES01'; Fqdn = $script:f9.Host1; CAs = $cas; Rows = 2; Templates = @('CEPEncryption'); LatestNotAfter = '2027-12-01'; Signals = @('RA certificates'); Requesters = @('CORP\NDES01$'); DomainSource = 'AD' })
            }
            Mock Find-MspkiNdesTemplateAccountHost {
                [pscustomobject]@{ Templates = @([pscustomobject]@{ Name = 'ExampleNdesSigning'; Why = 'Certificate Request Agent'; Published = $true; AclRead = $true }); Principals = @(); Lookups = 1; Server = 'dc01.corp.example.test'; NotContacted = @()
                    Hosts = @([pscustomobject]@{ Host = $script:f9.Host1; Templates = @('ExampleNdesSigning'); Principals = @('svc-ndes'); How = @('SPN HTTP/ndes01.corp.example.test of svc-ndes'); Constructed = $false }) }
            }
            Mock Resolve-MspkiDnsName { if ($script:f9.Fd -and $HostName -eq $script:f9.Fd) { $script:f9.Dfail } else { $script:f9.Dok } }
            Mock Get-MspkiNdesTransport { [pscustomobject]@{ Dns = $script:f9.Dok; Chosen = @{ Scheme = 'https'; Port = 443 }; Attempts = @('TCP 443: connects', 'TLS 443: OK'); FailCode = ''; FailLayer = ''; Tls = [pscustomobject]@{ Code = 'OK' } } }
            Mock Invoke-MspkiNdesProbe { [void]$script:f9.Log.Add([pscustomobject]@{ Host = $HostName; Scheme = $Scheme; Port = $Port; Admin = [bool]$IncludeAdmin }); & $script:f9.Pr }
            Mock Get-MspkiHostComputerAccount { $script:f9.Ac }
            Invoke-MspkiNdesAnalysis -Discovery $D -TimeoutSeconds 3 -SkipNetwork:$Skip -ListedAddress $L
        }
    }
    $script:hostFinding = { param($r) @($r.Findings | Where-Object { $_.Category -eq 'NDES' -and $_.Target -eq $script:ndes -and $_.Stage -eq 'Probe' })[0] }
}

Describe 'FIX-9 L5-G3: which listed addresses can name an NDES host' {
    It 'takes a full http:// or https:// SCEP service address (host, scheme and port kept), and nothing else' {
        $r = @(InModuleScope MspkiHealthCheck { ConvertTo-MspkiNdesListedAddress -Address @('https://NDES01.corp.example.test/certsrv/mscep/mscep.dll', 'http://ndes01.corp.example.test:8080/certsrv/mscep/', 'router01.corp.example.test', 'https://router01.corp.example.test/', 'https://user:pw@ndes02.corp.example.test/certsrv/mscep/mscep.dll') })
        @($r | Where-Object { $_.Valid }).Count | Should -Be 2
        $r[0].Host | Should -Be 'ndes01.corp.example.test'
        $r[0].Scheme | Should -Be 'https'
        $r[1].Scheme | Should -Be 'http'
        $r[1].Port | Should -Be 8080
        # A user name or password in the address is never kept (rule 7); a host name or a non-SCEP URL is the watch-list's alone.
        @($r | Where-Object { [string]$_.Address -match 'pw@' }).Count | Should -Be 0
        @($r | Where-Object { [string]$_.Host -eq 'router01.corp.example.test' }).Count | Should -Be 0
    }
    It 'refuses another path below the SCEP folder and an IP address, with the reason' {
        $r = @(InModuleScope MspkiHealthCheck { ConvertTo-MspkiNdesListedAddress -Address @('https://ndes01.corp.example.test/certsrv/mscep_admin/', 'https://192.0.2.10/certsrv/mscep/mscep.dll') })
        $r.Count | Should -Be 2
        @($r | Where-Object { $_.Valid }).Count | Should -Be 0
        $r[0].Reason | Should -Match 'SCEP service address'
        $r[1].Reason | Should -Match 'DNS'
    }
}

Describe 'FIX-9 L5-G3: the three steps (pure decision)' {
    It 'confirms only when (a), (b) and (c) all hold' {
        $d = & $script:decide $script:dnsOk (& $script:okProbe) $script:acctOk
        $d.Confirmed | Should -BeTrue
        $d.Step | Should -Be ''
        ($d.Evidence -join "`n") | Should -Match 'Step \(a\) held'
        ($d.Evidence -join "`n") | Should -Match 'Step \(b\) held: .*Example Issuing CA'
        ($d.Evidence -join "`n") | Should -Match 'Step \(c\) held'
    }
    It '(a) fails: the listed host does not resolve' {
        $d = & $script:decide $script:dnsFail $null $null
        $d.Confirmed | Should -BeFalse
        $d.Step | Should -Be 'a'
        $d.Reason | Should -Match 'did not resolve'
    }
    It '(b) fails: the SCEP service does not answer (the pool behind it stopped: HTTP 503 from the HTTP driver)' {
        $d = & $script:decide $script:dnsOk (& $script:poolStopped) $script:acctOk
        $d.Confirmed | Should -BeFalse
        $d.Step | Should -Be 'b'
        $d.Reason | Should -Match 'GetCACaps .*503'
    }
    It '(b) fails: the answer is not a SCEP capability list, or GetCACert returns no CA certificate' {
        $notScep = [pscustomobject]@{ GetCACaps = (& $script:http 200 ([System.Text.Encoding]::ASCII.GetBytes('<html>hello</html>'))); GetCACert = (& $script:http 200 $script:caCert.Public.RawData); AdminAnonymous = $null }
        (& $script:decide $script:dnsOk $notScep $script:acctOk).Step | Should -Be 'b'
        $noCert = [pscustomobject]@{ GetCACaps = (& $script:http 200 $script:capsBytes); GetCACert = (& $script:http 404); AdminAnonymous = $null }
        $n = & $script:decide $script:dnsOk $noCert $script:acctOk
        $n.Step | Should -Be 'b'
        $n.Reason | Should -Match 'GetCACert'
    }
    It '(b) fails: the CA certificates do not chain to an Enterprise CA this run found' {
        $d = & $script:decide $script:dnsOk (& $script:okProbe $script:otherCa) $script:acctOk
        $d.Step | Should -Be 'b'
        $d.Reason | Should -Match 'Enterprise CA'
        $e = & $script:decide $script:dnsOk (& $script:okProbe) $script:acctOk -Thumbs @()
        $e.Step | Should -Be 'b'
    }
    It '(c) fails: another host than the probable NDES host, no computer object, or the directory could not be searched' {
        $o = & $script:decide $script:dnsOk (& $script:okProbe) $script:acctOk -Probable 'scep-gw01.corp.example.test'
        $o.Step | Should -Be 'c'
        $o.Reason | Should -Match 'not a probable NDES host'
        $n = & $script:decide $script:dnsOk (& $script:okProbe) $script:acctNone
        $n.Step | Should -Be 'c'
        $n.Reason | Should -Match 'computer object'
        $u = & $script:decide $script:dnsOk (& $script:okProbe) $script:acctUnseen
        $u.Step | Should -Be 'c'
        $u.Confirmed | Should -BeFalse
    }
}

Describe 'FIX-9 L5-G3: the NDES stage with a listed address' {
    It 'success: the probable host is confirmed through the listed address, and the finding says so (normal user: template permissions only)' {
        $r = & $script:stage
        $f = & $script:hostFinding $r
        $f.Status | Should -Be 'Pass'
        $f.Message | Should -Match 'Confirmed through an address you listed'
        $f.Sources | Should -Contain 'User:WatchAddress'
        ($f.Evidence -join "`n") | Should -Match 'ReferencedEndpoint'
        # Only the two anonymous SCEP requests, at the listed scheme and port; never the admin page.
        @($script:probeLog | Where-Object { $_.Admin }).Count | Should -Be 0
        @($script:probeLog | Where-Object { $_.Host -ne $script:ndes }).Count | Should -Be 0
    }
    It 'success for an administrator too (the CA database also names the host): the same confirmation' {
        $r = & $script:stage -CaDatabase
        (& $script:hostFinding $r).Message | Should -Match 'Confirmed through an address you listed'
    }
    It 'the fault RP-15 repairs: the pool stopped, so step (b) fails; the host stays probable, no cause, the step is named (both accounts)' {
        foreach ($db in @($false, $true)) {
            $r = & $script:stage -Probe $script:poolStopped -CaDatabase:$db
            $f = & $script:hostFinding $r
            $f.StatusCode | Should -Be 'SERVICE_FAILING'
            $f.Confidence | Should -Not -Be 'Confirmed'
            @(@($f.ConfirmedCauses) | Where-Object { $_ }).Count | Should -Be 0
            $f.Message | Should -Match 'did not confirm this host'
            $f.Message | Should -Match 'step \(b\) failed'
            $f.Message | Should -Not -Match 'Confirmed through an address you listed'
        }
    }
    It '(a) fails in the stage: the host stays probable and the finding says which step' {
        $r = & $script:stage -FailDns $script:ndes
        $f = @($r.Findings | Where-Object { $_.Target -eq $script:ndes })
        ($f.Message -join "`n") | Should -Not -Match 'Confirmed through an address you listed'
        ($f.Message -join "`n") | Should -Match 'step \(a\) failed'
    }
    It '(c) fails in the stage: no computer object, so the host stays probable' {
        $r = & $script:stage -Account $script:acctNone
        $f = & $script:hostFinding $r
        $f.Message | Should -Match 'step \(c\) failed'
        $f.Message | Should -Not -Match 'Confirmed through an address you listed'
        ($f.Evidence -join "`n") | Should -Match 'ProbableCandidate'
    }
    It 'a listed SCEP address on a host that is not a probable NDES host is not used, and nothing is sent to that host' {
        $r = & $script:stage -Listed @('https://scep-gw09.corp.example.test/certsrv/mscep/mscep.dll')
        @($script:probeLog | Where-Object { $_.Host -eq 'scep-gw09.corp.example.test' }).Count | Should -Be 0
        $n = @($r.Findings | Where-Object { $_.Message -match 'scep-gw09' })
        $n.Count | Should -Be 1
        $n[0].Status | Should -Be 'Information'
        $n[0].Message | Should -Match 'step \(c\) failed'
    }
    It 'with -SkipNetwork nothing is contacted and nothing is confirmed' {
        $r = & $script:stage -SkipNetwork
        $script:probeLog.Count | Should -Be 0
        ((@($r.Findings) | ForEach-Object { $_.Message }) -join "`n") | Should -Not -Match 'Confirmed through an address you listed'
    }
    It 'only then is the host a reference: confirmed by the listed address, a later driver 503 confirms the pool cause' {
        # The first SCEP request set (the listed-address check) is answered; every later one gets the driver's 503. The counter and the
        # two answer builders live in the module scope, where the mock runs.
        InModuleScope MspkiHealthCheck { $script:f9n = 0 }
        $ok = $script:okProbe; $bad = $script:poolStopped
        $seq = [scriptblock]::Create('$script:f9n = 1 + [int]$script:f9n; if ($script:f9n -eq 1) { & $script:f9ok } else { & $script:f9bad }')
        InModuleScope MspkiHealthCheck -Parameters @{ O = $ok; B = $bad } { param($O, $B) $script:f9ok = $O; $script:f9bad = $B }
        $r = & $script:stage -Probe $seq
        $f = & $script:hostFinding $r
        $f.StatusCode | Should -Be 'SERVICE_FAILING'
        $f.Confidence | Should -Be 'Confirmed'
        @(@($f.ConfirmedCauses) | ForEach-Object { [string]$_.Cause }) | Should -Be @('ndes-pool-stopped')
        $f.Message | Should -Match 'Confirmed through an address you listed'
        $script:raceFinding = $f
    }
}

Describe 'FIX-12 D43 (VERIFY-2 V2-08): every address listed for a host is checked; one that passes (a), (b) and (c) confirms it' {
    BeforeAll {
        $script:wrongPort = 'https://ndes01.corp.example.test:8443/certsrv/mscep/mscep.dll'
        $script:timeoutProbe = { [pscustomobject]@{ GetCACaps = [pscustomobject]@{ HttpStatus = 0; Code = 'TIMEOUT'; Bytes = @(); Server = ''; Url = ''; ContentType = ''; Redirected = $false; ProxyMode = 'Direct (no proxy)' }; GetCACert = $null; AdminAnonymous = $null } }
        InModuleScope MspkiHealthCheck -Parameters @{ O = $script:okProbe; B = $script:timeoutProbe } { param($O, $B) $script:f9ok = $O; $script:f9bad = $B }
        # The SCEP service answers on the standard port only; port 8443 gets no answer in time.
        $script:byPort = [scriptblock]::Create('if ([int]$Port -eq 8443) { & $script:f9bad } else { & $script:f9ok }')
    }
    It 'confirms the host when a wrong address is listed BEFORE the right one (the order no longer decides)' {
        $r = & $script:stage -Listed @($script:wrongPort, $script:listed) -Probe $script:byPort
        $f = & $script:hostFinding $r
        $f.Message | Should -Match ('Confirmed through an address you listed \({0}\)' -f [regex]::Escape($script:listed))
        $f.Message | Should -Not -Match 'The host stays probable'
        # Both addresses were tried, at exactly their own scheme and port.
        @($script:probeLog | Where-Object { [int]$_.Port -eq 8443 }).Count | Should -BeGreaterThan 0
        ($f.Evidence -join "`n") | Should -Match '8443'
    }
    It 'stops at the first address that confirms the host: nothing more is sent for the ones after it' {
        $r = & $script:stage -Listed @($script:listed, $script:wrongPort) -Probe $script:byPort
        (& $script:hostFinding $r).Message | Should -Match 'Confirmed through an address you listed'
        @($script:probeLog | Where-Object { [int]$_.Port -eq 8443 }).Count | Should -Be 0
    }
    It 'names the failed step of each address when none confirms the host, and the host stays probable' {
        $r = & $script:stage -Listed @($script:wrongPort, 'http://ndes01.corp.example.test:8080/certsrv/mscep/mscep.dll') -Probe $script:timeoutProbe
        $f = & $script:hostFinding $r
        $f.Message | Should -Not -Match 'Confirmed through an address you listed'
        $f.Message | Should -Match '8443'
        $f.Message | Should -Match '8080'
        @([regex]::Matches([string]$f.Message, 'step \(b\) failed')).Count | Should -Be 2
        $f.Message | Should -Match 'The host stays probable'
    }
}

Describe 'FIX-9 L5-G3: a results file opened from disk (D28 unchanged)' {
    It 'never offers the script, even when the file says the cause was confirmed through a listed address' {
        $f = $script:raceFinding
        $f | Should -Not -BeNullOrEmpty
        $state = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } {
            param($F)
            $cat = @(Get-MspkiFixScriptCatalog | ForEach-Object { $e = $_.Clone(); if ([string]$e['Id'] -eq 'RP-15') { $e['State'] = 'Offerable'; $e['StateWhy'] = '' }; $e })
            $json = ConvertTo-Json -InputObject $F -Depth 12
            $loaded = ConvertFrom-MspkiJson -Text $json
            [pscustomobject]@{
                Live  = (Get-MspkiFixScriptState -Finding $F -Catalog $cat)
                Saved = (Get-MspkiFixScriptState -Finding $loaded -Catalog $cat -SavedReport)
                Msg   = [string]$loaded.Message
            }
        }
        $state.Msg | Should -Match 'Confirmed through an address you listed'
        $state.Live.State | Should -Be 'One'
        $state.Saved.State | Should -Be 'SavedReport'
        @($state.Saved.Views).Count | Should -Be 0
        $state.Saved.HasScript | Should -BeFalse
    }
}

Describe 'FIX-9 L5-G3: wiring' {
    It 'the run hands the listed addresses to the NDES stage' {
        $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:RepoRoot 'src\Start-MspkiHealthCheck.ps1'), [ref]$null, [ref]$null)
        $calls = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Invoke-MspkiNdesAnalysis' }, $true))
        $calls.Count | Should -Be 1
        $calls[0].Extent.Text | Should -Match '-ListedAddress\s+@\(\$WatchAddress\)'
    }
}
