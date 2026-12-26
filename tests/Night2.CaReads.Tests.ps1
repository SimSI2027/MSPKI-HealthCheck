# NIGHT-2 item 4 (owner decision D66, D11 widened for the Migration Planner): the CA-side reader also reads what a CA move needs: the
# validity and CRL periods, the publication addresses with their tokens, the exit modules, the database and log location and size, and
# whether CAPolicy.inf exists (name, size and date through the WMI file class; content only when the CA host is this computer).
# Limits: read methods only, the same remote-management channel, never admin$ or C$, administrator-only, never a finding of its own and
# never the exit code. Red on the old reader, then green.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Base = 'SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'
    $script:Ca = 'Example Issuing CA'
    $script:NewReg = {
        param([hashtable]$Extra = @{})
        $k = '{0}\{1}' -f $script:Base, $script:Ca
        $r = @{
            ($script:Base + '|Active|GetStringValue') = $script:Ca
            ($script:Base + '|DBDirectory|GetStringValue') = 'C:\Windows\system32\CertLog'
            ($script:Base + '|DBLogDirectory|GetStringValue') = 'C:\Windows\system32\CertLog'
            ($k + '|CommonName|GetStringValue') = $script:Ca
            ($k + '|ValidityPeriod|GetStringValue') = 'Years'; ($k + '|ValidityPeriodUnits|GetDWORDValue') = 2
            ($k + '|CRLPeriod|GetStringValue') = 'Weeks'; ($k + '|CRLPeriodUnits|GetDWORDValue') = 1
            ($k + '|CRLDeltaPeriod|GetStringValue') = 'Days'; ($k + '|CRLDeltaPeriodUnits|GetDWORDValue') = 0
            ($k + '|CRLPublicationURLs|GetMultiStringValue') = @('65:C:\Windows\system32\CertSrv\CertEnroll\%3%8%9.crl', '6:http://pki.corp.example.test/pki/%3%8%9.crl')
            ($k + '|CACertPublicationURLs|GetMultiStringValue') = @('1:C:\Windows\system32\CertSrv\CertEnroll\%1_%3%4.crt')
            ($k + '\ExitModules|Active|GetMultiStringValue') = @('CertificateAuthority_MicrosoftDefault.Exit')
            ($k + '\PolicyModules|Active|GetStringValue') = 'CertificateAuthority_MicrosoftDefault.Policy'
            ('SOFTWARE\Microsoft\Windows NT\CurrentVersion|SystemRoot|GetStringValue') = 'C:\Windows'
        }
        foreach ($x in $Extra.Keys) { $r[$x] = $Extra[$x] }
        return $r
    }
    $script:Files = @(
        [pscustomobject]@{ Name = 'c:\windows\system32\certlog\example issuing ca.edb'; FileSize = [uint64]104857600; Extension = 'edb'; Folder = 'C:\Windows\system32\CertLog' }
        [pscustomobject]@{ Name = 'c:\windows\system32\certlog\edb.log'; FileSize = [uint64]1048576; Extension = 'log'; Folder = 'C:\Windows\system32\CertLog' }
        [pscustomobject]@{ Name = 'c:\windows\system32\certlog\edb.chk'; FileSize = [uint64]8192; Extension = 'chk'; Folder = 'C:\Windows\system32\CertLog' }
        [pscustomobject]@{ Name = 'c:\windows\capolicy.inf'; FileSize = [uint64]412; Extension = 'inf'; LastModified = [datetime]::new(2026, 3, 1, 10, 0, 0, [DateTimeKind]::Utc); Folder = 'C:\Windows' }
    )
    $script:RunReader = {
        param([hashtable]$Reg, [object[]]$Files)
        $global:N2Reg = $Reg; $global:N2Files = $Files; $global:N2Calls = New-Object System.Collections.ArrayList
        InModuleScope MspkiHealthCheck {
            Mock New-CimSessionOption { $null }
            Mock New-CimSession { [pscustomobject]@{ Name = 'fake' } }
            Mock Remove-CimSession { } -RemoveParameterType CimSession
            Mock Invoke-CimMethod -RemoveParameterType CimSession {
                [void]$global:N2Calls.Add($MethodName)
                $key = '{0}|{1}|{2}' -f $Arguments.sSubKeyName, $Arguments.sValueName, $MethodName
                if ($global:N2Reg.ContainsKey($key)) {
                    $v = $global:N2Reg[$key]
                    if ($MethodName -eq 'GetDWORDValue') { return [pscustomobject]@{ ReturnValue = 0; uValue = $v } }
                    if ($MethodName -eq 'GetMultiStringValue') { return [pscustomobject]@{ ReturnValue = 0; sValue = @($v) } }
                    return [pscustomobject]@{ ReturnValue = 0; sValue = $v }
                }
                # A REG_SZ asked for as a multi-string: wrong type.
                $other = '{0}|{1}|GetStringValue' -f $Arguments.sSubKeyName, $Arguments.sValueName
                if ($MethodName -eq 'GetMultiStringValue' -and $global:N2Reg.ContainsKey($other)) { return [pscustomobject]@{ ReturnValue = 2147749893 } }
                return [pscustomobject]@{ ReturnValue = 1 }
            }
            Mock Get-CimInstance -RemoveParameterType CimSession {
                [void]$global:N2Calls.Add('CIM:' + $ClassName + ':' + $Filter + ':' + (@($Property) -join ','))
                if ($Filter -match "^Name='(.+)'$") { $n = $Matches[1] -replace '\\\\', '\'; return @($global:N2Files | Where-Object { $_.Name -ieq $n }) }
                if ($Filter -match "^Drive='([A-Za-z]:)' AND Path='(.+)'$") { $folder = $Matches[1] + ($Matches[2] -replace '\\\\', '\').TrimEnd('\'); return @($global:N2Files | Where-Object { $_.Folder -ieq $folder }) }
                return @()
            }
            & $script:MspkiCaConfigReader 'ca01.corp.example.test' 'Example Issuing CA' 5
        }
    }
}

AfterAll { Remove-Variable -Name N2Reg, N2Files, N2Calls -Scope Global -ErrorAction SilentlyContinue }

Describe 'The CA-side reader reads what a CA move needs (D66)' {
    It 'reads the periods, publication addresses with tokens, exit modules, database and log size and CAPolicy.inf presence' {
        $o = & $script:RunReader (& $script:NewReg) $script:Files
        $o.Outcome | Should -Be 'Read' -Because $o.Detail
        $m = $o.Values.Migration
        $m | Should -Not -BeNullOrEmpty
        $m.PeriodsRead | Should -BeTrue
        $m.Periods.ValidityPeriod | Should -Be 'Years'; $m.Periods.ValidityPeriodUnits | Should -Be 2
        $m.PublicationRead | Should -BeTrue
        @($m.CRLPublicationURLs) | Should -Contain '6:http://pki.corp.example.test/pki/%3%8%9.crl'
        $m.ExitModulesRead | Should -BeTrue
        @($m.ExitModules) | Should -Be @('CertificateAuthority_MicrosoftDefault.Exit')
        $m.DatabaseRead | Should -BeTrue
        $m.Database.DatabaseBytes | Should -Be 104857600
        $m.Database.LogBytes | Should -Be (1048576 + 8192)
        $m.CaPolicy.Read | Should -BeTrue
        $m.CaPolicy.Present | Should -BeTrue
        $m.CaPolicy.Size | Should -Be 412
        $m.CaPolicy.Path | Should -Be 'C:\Windows\CAPolicy.inf'
    }
    It 'reads an exit module list stored as a single string' {
        $k = '{0}\{1}\ExitModules' -f $script:Base, $script:Ca
        $reg = & $script:NewReg; $reg.Remove($k + '|Active|GetMultiStringValue'); $reg[$k + '|Active|GetStringValue'] = 'Example.CustomExit'
        $o = & $script:RunReader $reg $script:Files
        $o.Values.Migration.ExitModulesRead | Should -BeTrue
        @($o.Values.Migration.ExitModules) | Should -Be @('Example.CustomExit')
    }
    It 'says CAPolicy.inf is not there when the file class finds no such file' {
        $o = & $script:RunReader (& $script:NewReg) @($script:Files | Where-Object { $_.Extension -ne 'inf' })
        $o.Values.Migration.CaPolicy.Read | Should -BeTrue
        $o.Values.Migration.CaPolicy.Present | Should -BeFalse
    }
    It 'uses read methods and file names and sizes only: never a write method, never file content' {
        [void](& $script:RunReader (& $script:NewReg) $script:Files)
        @($global:N2Calls | Where-Object { $_ -notlike 'CIM:*' } | Select-Object -Unique | Sort-Object) | ForEach-Object { $_ | Should -BeIn @('GetBinaryValue', 'GetDWORDValue', 'GetMultiStringValue', 'GetStringValue') }
        foreach ($c in @($global:N2Calls | Where-Object { $_ -like 'CIM:*' -and $_ -ne "CIM:Win32_Service:Name='CertSvc':Name,State" })) { $c | Should -Match '^CIM:CIM_DataFile:' ; $c | Should -Match ':(Name,FileSize,Extension|Name,FileSize,LastModified)$' }
    }
    It 'contains no file share, UNC path, remote command or write in the reader' {
        $t = InModuleScope MspkiHealthCheck { $script:MspkiCaConfigReader.ToString() }
        $t = (@($t -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' })) -join "`n"
        $t | Should -Not -Match '(?i)admin\$|\bC\$|\\\\\\\\|Invoke-Command|Enter-PSSession|Copy-Item|Get-Content|Set\w*Value|Create\w*Key|Delete\w*|Win32_Process|\.Create\('
    }
}

Describe 'The values reach the run results, and never a finding or the exit code' {
    BeforeAll {
        $script:Raw = { param($Migration) @{ Outcome = 'Read'; Detail = ''; ActiveCa = 'Example Issuing CA'; KeyFound = $true; Values = @{ PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'; Migration = $Migration } } }
        $script:Mig = @{ PeriodsRead = $true; Periods = @{ ValidityPeriod = 'Years'; ValidityPeriodUnits = 2; CRLPeriod = 'Weeks'; CRLPeriodUnits = 1; CRLDeltaPeriod = 'Days'; CRLDeltaPeriodUnits = 0 }
            PublicationRead = $true; CRLPublicationURLs = @('65:C:\x\%3.crl'); CACertPublicationURLs = @('1:C:\x\%3.crt'); ExitModulesRead = $true; ExitModules = @('CertificateAuthority_MicrosoftDefault.Exit')
            DatabaseRead = $true; Database = @{ DatabaseDirectory = 'C:\Windows\system32\CertLog'; LogDirectory = 'C:\Windows\system32\CertLog'; DatabaseBytes = [int64]100; DatabaseFiles = 1; LogBytes = [int64]10; LogFiles = 2 }
            CaPolicy = @{ Read = $true; Present = $true; Path = 'C:\Windows\CAPolicy.inf'; Size = [int64]412; LastModified = '2026-03-01T10:00:00Z'; ContentRead = $false } }
        $script:Get = {
            param($Raw, [string]$HostName = 'ca01.corp.example.test')
            $global:N2Raw = $Raw
            InModuleScope MspkiHealthCheck -Parameters @{ H = $HostName } {
                param($H)
                [void](Initialize-MspkiRun)
                Mock Invoke-MspkiTimeLimitedScript { [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 5; Errors = @(); Output = @($global:N2Raw) } }
                Mock Read-MspkiLocalCaPolicyFile { 'Signature="$Windows NT$"' + "`r`n" + '[Certsrv_Server]' + "`r`n" + 'RenewalKeyLength=4096' }
                Get-MspkiCaConfiguration -CA ([pscustomobject]@{ Name = 'Example Issuing CA'; DnsHostName = $H })
            }
        }
    }
    AfterAll { Remove-Variable -Name N2Raw -Scope Global -ErrorAction SilentlyContinue }
    It 'passes the migration values through, with the periods in words (a delta CRL with 0 units is off)' {
        $c = & $script:Get (& $script:Raw $script:Mig)
        $c.Migration | Should -Not -BeNullOrEmpty
        $c.Migration.Periods.Validity | Should -Be '2 Years'
        $c.Migration.Periods.Crl | Should -Be '1 Weeks'
        $c.Migration.Periods.DeltaCrl | Should -Be 'off'
        $c.Migration.CrlPublicationUrls | Should -Be @('65:C:\x\%3.crl')
        $c.Migration.Database.DatabaseBytes | Should -Be 100
        $c.Migration.CaPolicy.Present | Should -BeTrue
        $c.Migration.CaPolicy.ContentRead | Should -BeFalse
    }
    It 'reads CAPolicy.inf content only when the CA host is this computer' {
        $id = InModuleScope MspkiHealthCheck { Get-MspkiLocalComputerIdentity }
        $local = $(if ($id.DnsDomain) { '{0}.{1}' -f $id.ComputerName, $id.DnsDomain } else { [string]$id.ComputerName })
        $c = & $script:Get (& $script:Raw $script:Mig) $local
        $c.Migration.CaPolicy.ContentRead | Should -BeTrue
        $c.Migration.CaPolicy.Content | Should -Match 'RenewalKeyLength=4096'
        $c2 = & $script:Get (& $script:Raw $script:Mig) 'ca01.corp.example.test'
        $c2.Migration.CaPolicy.ContentRead | Should -BeFalse
        $c2.Migration.CaPolicy.Content | Should -BeNullOrEmpty
    }
    It 'is empty, not guessed, when the host refused the read' {
        $c = & $script:Get @{ Outcome = 'Denied'; Detail = 'Access is denied.'; ActiveCa = ''; KeyFound = $false; Values = @{} }
        $c.Outcome | Should -Be 'Denied'
        $c.Migration | Should -BeNullOrEmpty
    }
    It 'adds no finding: the same findings with or without the migration values' {
        $ca = [pscustomobject]@{ Name = 'Example Issuing CA'; DnsHostName = 'ca01.corp.example.test'; Properties = $null }
        $with = & $script:Get (& $script:Raw $script:Mig)
        $without = & $script:Get (& $script:Raw $null)
        $a = @(InModuleScope MspkiHealthCheck -Parameters @{ CA = $ca; C = $with } { param($CA, $C) Test-MspkiCaConfiguration -CA $CA -Configuration $C } | ForEach-Object { $_.StatusCode + '|' + $_.Message })
        $b = @(InModuleScope MspkiHealthCheck -Parameters @{ CA = $ca; C = $without } { param($CA, $C) Test-MspkiCaConfiguration -CA $CA -Configuration $C } | ForEach-Object { $_.StatusCode + '|' + $_.Message })
        $a | Should -Be $b
    }
    It 'puts the values into the CA-side settings summary of the run' {
        $global:N2Cfg = & $script:Get (& $script:Raw $script:Mig)
        $s = InModuleScope MspkiHealthCheck {
            Mock Get-MspkiCaConfiguration { $global:N2Cfg }
            Mock Test-MspkiCaConfiguration { @() }
            (Invoke-MspkiCaConfigurationAnalysis -Discovery ([pscustomobject]@{ Inventory = [pscustomobject]@{ EnterpriseCAs = @([pscustomobject]@{ Name = 'Example Issuing CA'; DnsHostName = 'ca01.corp.example.test' }) } })).Summary
        }
        Remove-Variable -Name N2Cfg -Scope Global -ErrorAction SilentlyContinue
        $s[0].Migration.Periods.Validity | Should -Be '2 Years'
    }
}
