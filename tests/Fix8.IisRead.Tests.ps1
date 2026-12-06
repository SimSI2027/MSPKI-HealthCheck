# FIX-8 (owner decision D31): the run may read the state of the IIS site and application pool on a web server that is not a CA, only when
# this run's own evidence shows that host serving a PKI address. Read-only, in-box, administrator-only; "Could not check" when it cannot read.
# "Web site stopped" (cause web-site-stopped, RP-24) is stamped only when this read saw the site Stopped. The read never changes the exit code.
# Example names only (example.test). The reader itself is replaced by a fake: no test contacts a host.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:ReaderFile = Join-Path $script:RepoRoot 'src\Discovery\WebServerState.ps1'
    # One run of the evidence step on one CDP finding. $State: the fake IIS read; $Target: the fake read target; $Ca: Enterprise CA hosts.
    $script:Run = {
        param($State, $Target, [string[]]$Ca = @('ca01.corp.example.test'), [string]$Code = 'TCP_FAIL', [bool]$Refused = $true,
            [string]$Url = 'http://pki.corp.example.test/pki/Example-CA.crl', [string]$Trust = 'Authoritative', [switch]$SkipNetwork, [string]$Confidence = 'Confirmed')
        InModuleScope MspkiHealthCheck -Parameters @{ S = $State; T = $Target; Ca = $Ca; Code = $Code; Refused = $Refused; Url = $Url; Trust = $Trust; Skip = [bool]$SkipNetwork; Conf = $Confidence } {
            param($S, $T, $Ca, $Code, $Refused, $Url, $Trust, $Skip, $Conf)
            Reset-MspkiProbeCache
            Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test')
            $null = Add-MspkiLead -Url $Url -Kind 'CDP' -Source 'Cert:test:CDP' -Origin 'test' -Depth 0 -Trust $Trust
            $u = [Uri]$Url
            Set-MspkiProbeCacheEntry -Key ('tcp|{0}|{1}' -f $u.Host, $u.Port) -Value ([pscustomobject]@{ Target = ('{0}:{1}' -f $u.Host, $u.Port); Status = 'Fail'; StatusCode = 'TCP_FAIL'; Refused = $Refused; Error = 'refused' })
            $script:Fix8Calls = New-Object System.Collections.ArrayList
            Mock Get-MspkiWebHostReadTarget { $T }
            Mock Get-MspkiWebHostState { [void]$script:Fix8Calls.Add($HostName); $S }
            $msg = $(if ($Code -eq 'HTTP_500') { 'CDP endpoint {0} answered HTTP 503.' -f $Url } else { 'CDP endpoint {0} does not accept connections on TCP {1}.' -f $u.Host, $u.Port })
            $f = New-MspkiFinding -Stage 'Probe' -Category 'CDP' -Role 'CDPEndpoint' -Target $u.Host -Endpoint $Url -RelatedCA 'Example-CA' -Status 'Fail' -StatusCode $Code -Confidence $Conf `
                -Sources @('Cert:CDP') -Message $msg
            $before = Get-MspkiExitCode -Findings @($f)
            $inv = [pscustomobject]@{ EnterpriseCAs = @($Ca | ForEach-Object { [pscustomobject]@{ Name = 'Example-CA'; DnsHostName = $_ } }); AdContext = [pscustomobject]@{ ForestDomains = @('corp.example.test') } }
            $n = Add-MspkiWebSiteStateEvidence -Findings @($f) -Inventory $inv -TimeoutSeconds 5 -SkipNetwork:$Skip
            $after = Get-MspkiExitCode -Findings @($f)
            $views = @(Get-MspkiFixScriptView -Finding $f | Where-Object { $null -ne $_ })
            [pscustomobject]@{ N = $n; Finding = $f; Calls = @($script:Fix8Calls); Before = $before; After = $after; Views = $views
                Confidence = [string]$f.Confidence
                Causes = @(@($f.ConfirmedCauses) | Where-Object { $_ } | ForEach-Object { [string]$_.Cause }); Evidence = (@($f.Evidence) -join "`n") }
        }
    }
    $script:Site = {
        param([string]$SiteState = 'Stopped', [string]$Binding = '*:80:', [string]$PoolState = 'Started', [string]$Service = 'Running', [string]$Protocol = 'http')
        @{ Read = $true; Method = 'CIM'; Service = $Service; ServiceError = ''; Error = ''
            Sites = @(@{ Name = 'Default Web Site'; State = $SiteState; Bindings = @(@{ Protocol = $Protocol; Info = $Binding }); RootPool = 'DefaultAppPool'; Apps = @(@{ Path = '/'; Pool = 'DefaultAppPool' }) })
            Pools = @{ DefaultAppPool = $PoolState } }
    }
    $script:Remote = [pscustomobject]@{ HostName = 'web01.corp.example.test'; Local = $false; Allowed = $true; Why = '' }
}

Describe 'D31: the state of the IIS site confirms "web site stopped"' {
    It 'stamps web-site-stopped when the read saw the site that binds the port Stopped' {
        $r = & $script:Run -State (& $script:Site 'Stopped') -Target $script:Remote
        $r.Causes | Should -Contain 'web-site-stopped'
        $r.Evidence | Should -Match 'Default Web Site'
        $r.Evidence | Should -Match 'Stopped'
        $r.Calls | Should -Be @('web01.corp.example.test')
    }
    It 'offers RP-24 for it (Offerable entry, cause confirmed by this run)' {
        $r = & $script:Run -State (& $script:Site 'Stopped') -Target $script:Remote
        @($r.Views | Where-Object { [string]$_.Id -eq 'RP-24' }).Count | Should -Be 1
    }
    It 'stamps nothing when the site was read Started, and says so' {
        $r = & $script:Run -State (& $script:Site 'Started') -Target $script:Remote
        @($r.Causes).Count | Should -Be 0
        $r.Evidence | Should -Match 'Started'
        @($r.Views | Where-Object { [string]$_.Id -eq 'RP-24' }).Count | Should -Be 0
    }
    It 'stamps nothing when no site binds the port of the address, and names the other readings' {
        $r = & $script:Run -State (& $script:Site 'Stopped' '*:8080:') -Target $script:Remote
        @($r.Causes).Count | Should -Be 0
        $r.Evidence | Should -Match 'no web site binds'
    }
    It 'matches a host-header binding only for its own name' {
        $r = & $script:Run -State (& $script:Site 'Stopped' '*:80:other.corp.example.test') -Target $script:Remote
        @($r.Causes).Count | Should -Be 0
        $r2 = & $script:Run -State (& $script:Site 'Stopped' '*:80:pki.corp.example.test') -Target $script:Remote
        $r2.Causes | Should -Contain 'web-site-stopped'
    }
    It 'reports the application pool state as evidence only (HTTP 503, pool Stopped, site Started: no cause)' {
        $r = & $script:Run -State (& $script:Site 'Started' '*:80:' 'Stopped') -Target $script:Remote -Code 'HTTP_500'
        $r.Evidence | Should -Match 'DefaultAppPool'
        $r.Evidence | Should -Match 'Stopped'
        @($r.Causes).Count | Should -Be 0
    }
}

Describe 'D31: "Could not check", never a guess' {
    It 'says "Could not check" with the reason when the read failed, and stamps nothing' {
        $s = @{ Read = $false; Method = ''; Service = ''; ServiceError = ''; Error = 'the host refused this account'; Sites = @(); Pools = @{} }
        $r = & $script:Run -State $s -Target $script:Remote
        @($r.Causes).Count | Should -Be 0
        $r.Evidence | Should -Match 'Could not check'
        $r.Evidence | Should -Match 'administrator'
        @($r.Views | Where-Object { [string]$_.Id -eq 'RP-24' }).Count | Should -Be 0
    }
    It 'never changes the exit code (an administrator-only check, D19 and D27)' {
        foreach ($s in @((& $script:Site 'Stopped'), @{ Read = $false; Method = ''; Service = ''; ServiceError = ''; Error = 'refused'; Sites = @(); Pools = @{} })) {
            $r = & $script:Run -State $s -Target $script:Remote
            $r.After | Should -Be $r.Before
        }
    }
    It 'confirms a Referenced finding (an address named by a certificate, CRL or AD) when the read saw the site Stopped, as the 404.11 read does' {
        # FIX-8 live cycle L1: every refused-port finding of a real run is Referenced; the server's own state is what confirms it.
        $r = & $script:Run -State (& $script:Site 'Stopped') -Target $script:Remote -Confidence 'Referenced'
        $r.Causes | Should -Contain 'web-site-stopped'
        $r.Confidence | Should -Be 'Confirmed'
        @($r.Views | Where-Object { [string]$_.Id -eq 'RP-24' }).Count | Should -Be 1
    }
    It 'leaves a Referenced finding Referenced when the site was read Started or could not be read' {
        $r = & $script:Run -State (& $script:Site 'Started') -Target $script:Remote -Confidence 'Referenced'
        $r.Confidence | Should -Be 'Referenced'
        $r2 = & $script:Run -State @{ Read = $false; Method = ''; Service = ''; ServiceError = ''; Error = 'refused'; Sites = @(); Pools = @{} } -Target $script:Remote -Confidence 'Referenced'
        $r2.Confidence | Should -Be 'Referenced'
        @($r2.Causes).Count | Should -Be 0
    }
    It 'gives an inferred finding no cause' {
        $r = & $script:Run -State (& $script:Site 'Stopped') -Target $script:Remote -Confidence 'Inferred'
        @($r.Causes).Count | Should -Be 0
    }
}

Describe 'D31: bounded (only a non-CA host proven to serve a PKI address)' {
    It 'does not read a host that is a CA host' {
        $t = [pscustomobject]@{ HostName = 'ca01.corp.example.test'; Local = $false; Allowed = $true; Why = '' }
        $r = & $script:Run -State (& $script:Site 'Stopped') -Target $t -Url 'http://ca01.corp.example.test/CertEnroll/Example-CA.crl'
        @($r.Calls).Count | Should -Be 0
        @($r.Causes).Count | Should -Be 0
    }
    It 'does not read a host named only by an unverified lead' {
        $r = & $script:Run -State (& $script:Site 'Stopped') -Target $script:Remote -Trust 'Unverified'
        @($r.Calls).Count | Should -Be 0
    }
    It 'does not read with -SkipNetwork' {
        $r = & $script:Run -State (& $script:Site 'Stopped') -Target $script:Remote -SkipNetwork
        @($r.Calls).Count | Should -Be 0
    }
    It 'does not read for a timeout (not refused) or a passing address' {
        $r = & $script:Run -State (& $script:Site 'Stopped') -Target $script:Remote -Refused $false
        @($r.Calls).Count | Should -Be 0
    }
    It 'does not read a host the target step did not allow (outside the forest)' {
        $t = [pscustomobject]@{ HostName = 'web01.partner.example.test'; Local = $false; Allowed = $false; Why = 'outside the forest' }
        $r = & $script:Run -State (& $script:Site 'Stopped') -Target $t
        @($r.Calls).Count | Should -Be 0
    }
}

Describe 'D31: the reader is read-only and in-box (static checks)' {
    It 'uses only queries: no Start, Stop, Set, Recycle or remote command' {
        $text = Get-Content -LiteralPath $script:ReaderFile -Raw
        $text | Should -Match 'Get-Service'
        $text | Should -Match 'root/WebAdministration'
        $text | Should -Not -Match '(?i)\b(Start|Stop|Restart|Set|Suspend|Resume|New|Remove)-Service\b'
        $text | Should -Not -Match '(?i)\b(Start|Stop|Restart|Set|New|Remove)-(Web|IIS)\w*'
        $text | Should -Not -Match '(?i)Invoke-Command|Enter-PSSession|New-PSSession|Invoke-WmiMethod|Set-CimInstance|appcmd|ServerManager|AdminManager'
        $methods = @([regex]::Matches($text, "-MethodName\s+'?(\w+)'?") | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
        $methods | Should -Be @('GetState')
    }
    It 'cause web-site-stopped is confirmable in the registry' {
        InModuleScope MspkiHealthCheck {
            $c = Get-MspkiFixCause -Id 'web-site-stopped'
            $c | Should -Not -BeNullOrEmpty
            ($c.ContainsKey('Confirmable') -and $c['Confirmable'] -eq $false) | Should -BeFalse
        }
    }
}

Describe 'D31: picking the site for an address (pure)' {
    It 'prefers a binding with the address''s own host name over a wildcard binding' {
        InModuleScope MspkiHealthCheck {
            $s = @{ Read = $true; Sites = @(
                    @{ Name = 'A'; State = 'Started'; Bindings = @(@{ Protocol = 'http'; Info = '*:80:' }); RootPool = 'P1'; Apps = @() },
                    @{ Name = 'B'; State = 'Stopped'; Bindings = @(@{ Protocol = 'http'; Info = '*:80:pki.corp.example.test' }); RootPool = 'P2'; Apps = @() }); Pools = @{} }
            $m = Select-MspkiWebSiteForAddress -State $s -Url 'http://pki.corp.example.test/pki/x.crl'
            @($m.Sites | ForEach-Object { $_.Name }) | Should -Be @('B')
        }
    }
    It 'picks the pool of the longest application path' {
        InModuleScope MspkiHealthCheck {
            $s = @{ Read = $true; Sites = @(@{ Name = 'A'; State = 'Started'; Bindings = @(@{ Protocol = 'http'; Info = '*:80:' }); RootPool = 'Root'; Apps = @(@{ Path = '/'; Pool = 'Root' }, @{ Path = '/ocsp'; Pool = 'OcspPool' }) }); Pools = @{ Root = 'Started'; OcspPool = 'Stopped' } }
            $m = Select-MspkiWebSiteForAddress -State $s -Url 'http://web01.corp.example.test/ocsp/'
            $m.Pool | Should -Be 'OcspPool'
            $m.PoolState | Should -Be 'Stopped'
        }
    }
}

Describe 'D31: why a read failed, in plain words (pure)' {
    It 'says that this account may not read the IIS configuration when the module asks for elevation (live cycle L1, normal user)' {
        InModuleScope MspkiHealthCheck {
            ConvertTo-MspkiWebReadReason -Detail 'Process should have elevated status to access IIS configuration data.' -Local $true | Should -Be 'this account may not read the IIS configuration of this computer'
            ConvertTo-MspkiWebReadReason -Detail 'Access is denied.' -Local $false | Should -Be 'the web server refused this account'
            ConvertTo-MspkiWebReadReason -Detail 'Invalid namespace' | Should -Match 'not installed'
        }
    }
}