# NIGHT-1 C2 (REQUIREMENTS IC-01 to IC-05): opt-in, read-only inventory of what each CA issued. Red then green: every test failed before the
# reader, the paging loop, the summaries, the CSV and the switches existed. The CA view is a fake (no CA is contacted).
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force

    # A fake of the in-box CA view COM object (ICertView2): columns by name, restrictions applied to an in-memory table.
    $script:newFakeView = {
        param([object[]]$Table, [string]$FailWith = '')
        $v = [pscustomobject]@{ Table = @($Table); Cols = (New-Object System.Collections.ArrayList); Restr = (New-Object System.Collections.ArrayList); Names = @{}; Fail = $FailWith; Config = '' }
        $v | Add-Member -MemberType ScriptMethod -Name OpenConnection -Value { param($c) if ($this.Fail) { $ex = New-Object System.Runtime.InteropServices.COMException('fake failure', [int]([Convert]::ToInt32($this.Fail, 16))); throw $ex }; $this.Config = $c }
        $v | Add-Member -MemberType ScriptMethod -Name SetResultColumnCount -Value { param($n) }
        $v | Add-Member -MemberType ScriptMethod -Name GetColumnIndex -Value { param($flag, $name) $i = 100 + ([string]$name).Length * 7 + [int][char]([string]$name)[0]; $this.Names[$i] = [string]$name; return $i }
        $v | Add-Member -MemberType ScriptMethod -Name SetResultColumn -Value { param($i) [void]$this.Cols.Add($this.Names[$i]) }
        $v | Add-Member -MemberType ScriptMethod -Name SetRestriction -Value { param($i, $op, $sort, $val) [void]$this.Restr.Add([pscustomobject]@{ Col = $this.Names[$i]; Op = $op; Sort = $sort; Val = $val }) }
        $v | Add-Member -MemberType ScriptMethod -Name OpenView -Value {
            $rows = @($this.Table)
            foreach ($r in $this.Restr) {
                $rows = @($rows | Where-Object {
                    $x = $_[$r.Col]
                    switch ($r.Op) { 1 { $x -eq $r.Val } 2 { $x -lt $r.Val } 4 { $x -le $r.Val } 8 { $x -ge $r.Val } 16 { $x -gt $r.Val } default { $true } } })
            }
            $rows = @($rows | Sort-Object { [int]$_['Request.RequestID'] })
            $cols = @($this.Cols)
            $e = [pscustomobject]@{ Rows = $rows; Pos = -1; Cols = $cols }
            $e | Add-Member -MemberType ScriptMethod -Name Next -Value { $this.Pos++; if ($this.Pos -lt $this.Rows.Count) { return $this.Pos } else { return -1 } }
            $e | Add-Member -MemberType ScriptMethod -Name EnumCertViewColumn -Value {
                $row = $this.Rows[$this.Pos]
                $c = [pscustomobject]@{ Row = $row; Cols = $this.Cols; Pos = -1 }
                $c | Add-Member -MemberType ScriptMethod -Name Next -Value { $this.Pos++; if ($this.Pos -lt $this.Cols.Count) { return $this.Pos } else { return -1 } }
                $c | Add-Member -MemberType ScriptMethod -Name GetName -Value { return $this.Cols[$this.Pos] }
                $c | Add-Member -MemberType ScriptMethod -Name GetValue -Value { param($f) return $this.Row[$this.Cols[$this.Pos]] }
                return $c
            }
            return $e
        }
        return $v
    }
    $script:row = {
        param([int]$Id, [string]$Template = 'User', [string]$Requester = 'CORP\std-user', [int]$Disp = 20, [int]$DaysLeft = 200)
        @{ 'Request.RequestID' = $Id; 'CertificateTemplate' = $Template; 'Request.RequesterName' = $Requester; 'CommonName' = ('device{0:D2}' -f $Id)
            'NotBefore' = [datetime]'2026-01-01T00:00:00Z'; 'NotAfter' = ([datetime]'2026-11-30T00:00:00Z').AddDays($DaysLeft); 'SerialNumber' = ('{0:x8}' -f (0x1000 + $Id)); 'Request.Disposition' = $Disp }
    }
    $script:ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; Config = 'sub-ca01.pki.example.test\Example-Sub-CA'; Templates = @('User', 'Machine'); Properties = [pscustomobject]@{ Templates = @() } }
}

Describe 'The CA database reader (IC-01, IC-05)' {
    It 'asks only for the text, number and date columns, never for a certificate or key blob' {
        $fake = & $script:newFakeView @((& $script:row 1))
        $r = InModuleScope MspkiHealthCheck -Parameters @{ V = $fake } { param($V) & $script:MspkiIssuedDbReader 'x\y' 0 10 $V }
        # PQC-2 (PQ1-2) added the public-key algorithm identifier and the key length (an OID and a number, not key material).
        @($fake.Cols) | Should -Be @('Request.RequestID', 'CertificateTemplate', 'Request.RequesterName', 'CommonName', 'NotBefore', 'NotAfter', 'SerialNumber', 'Request.Disposition', 'PublicKeyAlgorithm', 'PublicKeyLength')
        (@($fake.Cols) -join ' ') | Should -Not -Match 'Raw|Binary|Blob'
        (@($fake.Cols | Where-Object { $_ -match 'Key' }) -join ' ') | Should -Be 'PublicKeyAlgorithm PublicKeyLength'
        $r.Rows.Count | Should -Be 1
    }
    It 'restricts to issued and revoked certificates after the last request id, sorted by request id' {
        $t = @((& $script:row 1), (& $script:row 2 -Disp 21), (& $script:row 3 -Disp 30), (& $script:row 4 -Disp 9), (& $script:row 5))
        $fake = & $script:newFakeView $t
        $r = InModuleScope MspkiHealthCheck -Parameters @{ V = $fake } { param($V) & $script:MspkiIssuedDbReader 'x\y' 1 10 $V }
        @($r.Rows | ForEach-Object { [int]$_['request.requestid'] }) | Should -Be @(2, 5)
        $first = $fake.Restr[0]
        $first.Col | Should -Be 'Request.RequestID'; $first.Op | Should -Be 16; $first.Sort | Should -Be 1
    }
    It 'reads one page and says whether there is more' {
        $fake = & $script:newFakeView @(1..7 | ForEach-Object { & $script:row $_ })
        $r = InModuleScope MspkiHealthCheck -Parameters @{ V = $fake } { param($V) & $script:MspkiIssuedDbReader 'x\y' 0 5 $V }
        $r.Rows.Count | Should -Be 5
        $r.More | Should -BeTrue
        $r.LastId | Should -Be 5
    }
    It 'returns the HRESULT of a failure instead of throwing' {
        $fake = & $script:newFakeView @() '80070005'
        $r = InModuleScope MspkiHealthCheck -Parameters @{ V = $fake } { param($V) & $script:MspkiIssuedDbReader 'x\y' 0 5 $V }
        $r.Fatal.HResult | Should -Be '80070005'
    }
}

Describe 'Get-MspkiIssuedCertificateInventory: paging, cap, cancel, honest status (IC-02, IC-03)' {
    BeforeEach {
        $script:S = @{ Table = @(); Fail = ''; Calls = 0; CancelAfter = 0 }; $st = $script:S
        Mock -ModuleName MspkiHealthCheck Invoke-MspkiIssuedCertificatePage {
            $st.Calls++
            if ($st.Fail) { return [pscustomobject]@{ Completed = $true; TimedOut = $false; Errors = @(); Result = @{ Rows = @(); Fatal = @{ HResult = $st.Fail; Message = 'fake' }; More = $false; LastId = $AfterId } } }
            $rows = @($st.Table | Where-Object { [int]$_['request.requestid'] -gt $AfterId } | Select-Object -First ($PageSize + 1))
            $more = ($rows.Count -gt $PageSize)
            $page = @($rows | Select-Object -First $PageSize)
            $last = $AfterId; if ($page.Count -gt 0) { $last = [int]$page[-1]['request.requestid'] }
            return [pscustomobject]@{ Completed = $true; TimedOut = $false; Errors = @(); Result = @{ Rows = $page; Fatal = $null; More = $more; LastId = $last } }
        }
        Mock -ModuleName MspkiHealthCheck Test-MspkiCancelled { ($st.CancelAfter -gt 0 -and $st.Calls -ge $st.CancelAfter) }
    }
    It 'reads every page until the CA has no more rows' {
        InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca; S = $script:S } { param($CA, $S)
            $S.Table = @(1..12 | ForEach-Object { @{ 'request.requestid' = "$_"; 'certificatetemplate' = 'User'; 'request.requestername' = 'CORP\std-user'; 'commonname' = 'x'; 'notbefore' = '2026-01-01T00:00:00Z'; 'notafter' = '2027-01-01T00:00:00Z'; 'serialnumber' = 'ab'; 'request.disposition' = '20' } })
            $r = Get-MspkiIssuedCertificateInventory -CA $CA -MaxRows 100 -PageSize 5
            $r.Status | Should -Be 'Read'
            @($r.Rows).Count | Should -Be 12
            $r.Truncated | Should -BeFalse
            $S.Calls | Should -Be 3
            @($r.Findings)[0].StatusCode | Should -Be 'OK'
        }
    }
    It 'stops at the cap and says so (truncated)' {
        InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca; S = $script:S } { param($CA, $S)
            $S.Table = @(1..30 | ForEach-Object { @{ 'request.requestid' = "$_"; 'request.disposition' = '20' } })
            $r = Get-MspkiIssuedCertificateInventory -CA $CA -MaxRows 10 -PageSize 4
            @($r.Rows).Count | Should -Be 10
            $r.Truncated | Should -BeTrue
            $r.Status | Should -Be 'Truncated'
            $f = @($r.Findings)[0]
            $f.StatusCode | Should -Be 'SIZE_LIMIT'
            $f.Message | Should -Match 'cap of 10 rows'
        }
    }
    It 'stops between pages when the run is cancelled' {
        InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca; S = $script:S } { param($CA, $S)
            $S.Table = @(1..30 | ForEach-Object { @{ 'request.requestid' = "$_"; 'request.disposition' = '20' } }); $S.CancelAfter = 1
            $r = Get-MspkiIssuedCertificateInventory -CA $CA -MaxRows 100 -PageSize 4
            $r.Status | Should -Be 'Cancelled'
            @($r.Rows).Count | Should -Be 4
        }
    }
    It 'says "component not present" when the CA view class is not registered (distinct status)' {
        InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca; S = $script:S } { param($CA, $S)
            $S.Fail = '80040154'
            $r = Get-MspkiIssuedCertificateInventory -CA $CA
            $r.Status | Should -Be 'Unsupported'
            $f = @($r.Findings)[0]
            $f.StatusCode | Should -Be 'UNSUPPORTED'
            $f.Message | Should -Match 'CA database reader \(part of the AD CS management tools\)'
            $f.Message | Should -Match 'not installed on this computer'
        }
    }
    It 'says "permission denied" when the CA refuses this account (distinct status, what is needed)' {
        InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca; S = $script:S } { param($CA, $S)
            $S.Fail = '80070005'
            $r = Get-MspkiIssuedCertificateInventory -CA $CA
            $r.Status | Should -Be 'PermissionDenied'
            $f = @($r.Findings)[0]
            $f.StatusCode | Should -Be 'PERMISSION_DENIED'
            $f.Message | Should -Match 'database'
            ($f.Notes + ' ' + $f.Message) | Should -Match 'Read permission|CA administrator|certificate manager'
        }
    }
    It 'does not try a CA that did not answer earlier, nor with -SkipNetwork' {
        InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca; S = $script:S } { param($CA, $S)
            $unread = [pscustomobject]@{ Name = 'Example-Root-CA'; Config = 'root-ca01\Example-Root-CA'; Templates = @(); Properties = $null }
            (Get-MspkiIssuedCertificateInventory -CA $unread).Status | Should -Be 'NotRead'
            (Get-MspkiIssuedCertificateInventory -CA $CA -SkipNetwork).Status | Should -Be 'NotRead'
            $S.Calls | Should -Be 0
        }
    }
}

Describe 'Get-MspkiIssuedCertificateSummary (IC-04)' {
    It 'counts by template, expiring in 30/60/90 days, top requesters and certificates from templates no CA publishes now' {
        InModuleScope MspkiHealthCheck {
            $now = [datetime]'2026-11-30T00:00:00Z'
            $mk = { param($id, $tpl, $req, $days, $st = 'Issued') [pscustomobject]@{ RequestId = $id; Template = $tpl; Requester = $req; CommonName = 'x'; NotBefore = '2026-01-01T00:00:00Z'; NotAfter = $now.AddDays($days).ToString('yyyy-MM-ddTHH:mm:ssZ'); SerialNumber = 'a'; Status = $st } }
            $rows = @((& $mk 1 'User' 'CORP\a' 10), (& $mk 2 'User' 'CORP\a' 45), (& $mk 3 'Machine' 'CORP\b' 80), (& $mk 4 'OldTpl' 'CORP\a' 300), (& $mk 5 'User' 'CORP\c' -5), (& $mk 6 'User' 'CORP\c' 20 'Revoked'))
            $s = Get-MspkiIssuedCertificateSummary -Rows $rows -Now $now -PublishedTemplates @('User', 'Machine')
            $s.Total | Should -Be 6
            $s.Revoked | Should -Be 1
            $s.Expired | Should -Be 1
            $s.Expiring30 | Should -Be 1
            $s.Expiring60 | Should -Be 2
            $s.Expiring90 | Should -Be 3
            (@($s.ByTemplate) | Where-Object Template -eq 'User').Count | Should -Be 4
            @($s.TopRequesters)[0].Requester | Should -Be 'CORP\a'
            @($s.TopRequesters)[0].Count | Should -Be 3
            $s.FromUnpublishedTemplates.Count | Should -Be 1
            @($s.FromUnpublishedTemplates.Templates) | Should -Be @('OldTpl')
        }
    }
    It 'names a template by its AD name when the database holds the template OID' {
        InModuleScope MspkiHealthCheck {
            $map = @{ '1.3.6.1.4.1.311.21.8.1.2' = 'Example-WebServer' }
            $r = ConvertTo-MspkiIssuedRow -Row @{ 'request.requestid' = '7'; 'certificatetemplate' = '1.3.6.1.4.1.311.21.8.1.2'; 'request.disposition' = '21' } -TemplateOidMap $map
            $r.Template | Should -Be 'Example-WebServer'
            $r.TemplateOid | Should -Be '1.3.6.1.4.1.311.21.8.1.2'
            $r.Status | Should -Be 'Revoked'
        }
    }
}

Describe 'issued-certificates.csv and the switches (IC-01, IC-03, IC-05)' {
    It 'writes the eight columns plus the CA, neutralising formula starters' {
        InModuleScope MspkiHealthCheck {
            $rows = @([pscustomobject]@{ CA = 'Example-Sub-CA'; RequestId = '1'; Template = 'User'; TemplateOid = ''; Requester = 'CORP\std-user'; CommonName = '=cmd'; NotBefore = 'a'; NotAfter = 'b'; SerialNumber = 'c'; Status = 'Issued' })
            $t = ConvertTo-MspkiIssuedCertificateCsv -Rows $rows
            $l = @($t -split "`r`n" | Where-Object { $_ })
            $l[0] | Should -Be '"CA","Request id","Template","Requester","Common name","Valid from","Valid to","Serial number","Status"'
            $l[1] | Should -Match "'=cmd"
        }
    }
    It 'is off by default, with a cap of 50,000 rows, in both entry points' {
        $cmd = Get-Command (Join-Path $PSScriptRoot '..\Invoke-MspkiHealthCheck.ps1')
        $cmd.Parameters['IncludeIssuedCertificates'].ParameterType | Should -Be ([switch])
        $cmd.ScriptBlock.Ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'IssuedCertificateMaxRows' } | ForEach-Object { $_.DefaultValue.Extent.Text } | Should -Be '50000'
        $s = Get-Command Start-MspkiHealthCheck
        $s.Parameters['IncludeIssuedCertificates'].ParameterType | Should -Be ([switch])
        $s.ScriptBlock.Ast.Body.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'IssuedCertificateMaxRows' } | ForEach-Object { $_.DefaultValue.Extent.Text } | Should -Be '50000'
    }
    It 'uses plain COM automation only: no certutil, no compiled code, no request or admin interface' {
        $p = Join-Path $PSScriptRoot '..\src\Discovery\IssuedCertificates.ps1'
        $t = [IO.File]::ReadAllText($p)
        $t | Should -Not -Match '(?i)certutil'
        $t | Should -Not -Match '(?i)Add-Type'
        $t | Should -Not -Match '(?i)CertificateAuthority\.(Admin|Request)'
        $t | Should -Match 'CertificateAuthority\.View'
    }
}

Describe 'Every non-passing status of the inventory explains itself (knowledge topics)' {
    It 'maps component missing, read refused and the cap to their own topics' {
        InModuleScope MspkiHealthCheck {
            $c = @{ Category = 'CA'; Target = 'Example-Sub-CA'; Sources = @('CA:CertificateAuthority.View'); Scope = 'Local' }
            $a = New-MspkiFinding @c -Status Skipped -StatusCode UNSUPPORTED -Confidence Confirmed -Message 'The certificates issued by Example-Sub-CA were not read: the CA administration view component (CertificateAuthority.View) is not installed on this computer.'
            $b = New-MspkiFinding @c -Status Skipped -StatusCode PERMISSION_DENIED -Confidence Confirmed -Message 'The certificates issued by Example-Sub-CA were not read: the CA refused to let this account read its database.'
            $z = New-MspkiFinding @c -Status Information -StatusCode SIZE_LIMIT -Confidence Confirmed -Message 'The certificates issued by Example-Sub-CA were read up to the cap of 10 rows: the CA holds more.'
            (Get-MspkiFindingDiagnosis -Finding $a).Topic | Should -Be 'ISSUED_VIEW_MISSING'
            (Get-MspkiFindingDiagnosis -Finding $b).Topic | Should -Be 'ISSUED_READ_DENIED'
            (Get-MspkiFindingDiagnosis -Finding $z).Topic | Should -Be 'ISSUED_TRUNCATED'
        }
    }
}