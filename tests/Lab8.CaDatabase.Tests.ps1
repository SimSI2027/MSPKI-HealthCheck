#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
# The dates of a CA database. The CA view object hands them over in UTC WITHOUT saying so (DateTimeKind Unspecified), measured on a real CA: the product took
# them for local time and converted them a second time, so each date was off by the computer's time zone. The older stand-in used dates marked as local time,
# a shape a real CA never returns, and hid it. The tests below use the measured shape. (On a computer that runs in UTC both ways give the same result.)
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
    $script:utc = { param([string]$Text) [datetime]::ParseExact($Text, 'yyyy-MM-ddTHH:mm:ss', [Globalization.CultureInfo]::InvariantCulture) }
    $script:dbRow = {
        param([int]$Id, [string]$From, [string]$To, [int]$Disp = 20)
        @{ 'Request.RequestID' = $Id; 'CertificateTemplate' = 'User'; 'Request.RequesterName' = 'CORP\std-user'; 'CommonName' = "device$Id"; 'NotBefore' = (& $script:utc $From); 'NotAfter' = (& $script:utc $To)
            'SerialNumber' = ('{0:x8}' -f $Id); 'Request.Disposition' = $Disp; 'PublicKeyAlgorithm' = '1.2.840.113549.1.1.1'; 'PublicKeyLength' = 2048 }
    }
}

Describe 'The dates of a CA database are shown as the CA stored them' {
    It 'the stand-in has the shape of the real object: a date without a time zone mark' {
        (& $script:utc '2027-12-23T23:23:33').Kind | Should -Be 'Unspecified'
    }
    It 'issued certificates: from and to are the UTC times of the certificate' {
        $v = & $script:newFakeView @(& $script:dbRow 1 '2026-12-23T23:23:33' '2027-12-23T23:23:33')
        $r = InModuleScope MspkiHealthCheck -Parameters @{ V = $v } { param($V) ConvertTo-MspkiIssuedRow -Row (& $script:MspkiIssuedDbReader 'x\y' 0 10 $V).Rows[0] -CaName 'x' }
        $r.NotBefore | Should -Be '2026-12-23T23:23:33Z'
        $r.NotAfter | Should -Be '2027-12-23T23:23:33Z'
    }
    It 'NDES evidence: from and to are the UTC times of the certificate' {
        $v = & $script:newFakeView @(& $script:dbRow 1 '2026-12-23T23:23:33' '2027-12-23T23:23:33')
        $r = InModuleScope MspkiHealthCheck -Parameters @{ V = $v } { param($V) $x = & $script:MspkiNdesDbReader 'x\y' @('User') 10 $V; if ($null -ne $x.Fatal) { throw $x.Fatal.Message }; ConvertTo-MspkiNdesRow -Row $x.Rows[0] }
        $r.NotBefore | Should -Be '2026-12-23T23:23:33Z'
        $r.NotAfter | Should -Be '2027-12-23T23:23:33Z'
    }
    It 'a certificate that expired an hour ago counts as expired, and one that expires in an hour as valid' {
        $v = & $script:newFakeView @((& $script:dbRow 1 '2026-01-01T00:00:00' '2026-12-23T11:00:00'), (& $script:dbRow 2 '2026-01-01T00:00:00' '2026-12-23T13:00:00'))
        $s = InModuleScope MspkiHealthCheck -Parameters @{ V = $v } {
            param($V) $rows = @((& $script:MspkiIssuedDbReader 'x\y' 0 10 $V).Rows | ForEach-Object { ConvertTo-MspkiIssuedRow -Row $_ -CaName 'x' })
            Get-MspkiIssuedCertificateSummary -Rows $rows -Now ([datetime]::SpecifyKind([datetime]'2026-12-23T12:00:00', 'Utc')) -PublishedTemplates @('User')
        }
        $s.Expired | Should -Be 1
        $s.Valid | Should -Be 1
    }
}

Describe 'The counts of issued certificates add up' {
    It 'a certificate that was revoked and has expired since is counted as revoked, not as an expired one too: issued = valid + expired' {
        $v = & $script:newFakeView @((& $script:dbRow 1 '2026-01-01T00:00:00' '2028-01-01T00:00:00'), (& $script:dbRow 2 '2026-01-01T00:00:00' '2026-06-01T00:00:00'), (& $script:dbRow 3 '2026-01-01T00:00:00' '2026-06-01T00:00:00' 21))
        $s = InModuleScope MspkiHealthCheck -Parameters @{ V = $v } {
            param($V) $rows = @((& $script:MspkiIssuedDbReader 'x\y' 0 10 $V).Rows | ForEach-Object { ConvertTo-MspkiIssuedRow -Row $_ -CaName 'x' })
            Get-MspkiIssuedCertificateSummary -Rows $rows -Now ([datetime]::SpecifyKind([datetime]'2026-12-23T12:00:00', 'Utc')) -PublishedTemplates @('User')
        }
        $s.Issued | Should -Be 2
        $s.Revoked | Should -Be 1
        $s.Expired | Should -Be 1
        $s.Issued | Should -Be ($s.Valid + $s.Expired)
    }
}