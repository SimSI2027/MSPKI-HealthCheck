# FIX-4 of 2026-12-14 (CHECK-4 C4-02): a read of issued certificates that was cut short (the row limit, or a cancelled run) is not a read of all
# of them. The reader gives the oldest certificates first, so the newest, which matter here, are the ones that are missing. Stage 4 then
# says "could not check" and why, never "not met", and the coverage never says "Read". The rows go through the product's own reader,
# its paging, its summary and its analysis; only the CA's database is a stand-in (no CA is contacted). Generic test names.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($guiFile in 'GuiModel.ps1', 'GuiView.ps1', 'GuiQuantum.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $guiFile)) }
    . (Join-Path $PSScriptRoot 'Gui8.QuantumEstate.ps1')
    # The in-box CA view, as far as the reader uses it: the first restriction is "request id above the last page's".
    $script:View = {
        param([object[]]$Table)
        $v = [pscustomobject]@{ Table = @($Table); Cols = (New-Object System.Collections.ArrayList); Names = @{}; After = [int64]0; First = $true }
        $v | Add-Member -MemberType ScriptMethod -Name OpenConnection -Value { param($c) }
        $v | Add-Member -MemberType ScriptMethod -Name SetResultColumnCount -Value { param($n) }
        $v | Add-Member -MemberType ScriptMethod -Name GetColumnIndex -Value { param($flag, $name) $i = $this.Names.Count + 1; $this.Names[$i] = [string]$name; return $i }
        $v | Add-Member -MemberType ScriptMethod -Name SetResultColumn -Value { param($i) [void]$this.Cols.Add($this.Names[$i]) }
        $v | Add-Member -MemberType ScriptMethod -Name SetRestriction -Value { param($i, $op, $sort, $val) if ($this.First) { $this.After = [int64]$val; $this.First = $false } }
        $v | Add-Member -MemberType ScriptMethod -Name OpenView -Value {
            $after = $this.After
            $e = [pscustomobject]@{ Rows = @($this.Table | Where-Object { [int64]$_['Request.RequestID'] -gt $after }); Pos = -1; Cols = @($this.Cols) }
            $e | Add-Member -MemberType ScriptMethod -Name Next -Value { $this.Pos++; if ($this.Pos -lt $this.Rows.Count) { return $this.Pos } else { return -1 } }
            $e | Add-Member -MemberType ScriptMethod -Name EnumCertViewColumn -Value {
                $c = [pscustomobject]@{ Row = $this.Rows[$this.Pos]; Cols = $this.Cols; Pos = -1 }
                $c | Add-Member -MemberType ScriptMethod -Name Next -Value { $this.Pos++; if ($this.Pos -lt $this.Cols.Count) { return $this.Pos } else { return -1 } }
                $c | Add-Member -MemberType ScriptMethod -Name GetName -Value { return $this.Cols[$this.Pos] }
                $c | Add-Member -MemberType ScriptMethod -Name GetValue -Value { param($f) return $this.Row[$this.Cols[$this.Pos]] }
                return $c }
            return $e }
        return $v
    }
    # Twelve certificates, request 1 to 12: RSA, and the last one ML-DSA when asked, all valid and all issued to other requesters.
    $script:Table = { param([bool]$LastIsPostQuantum) @(1..12 | ForEach-Object {
                $pq = ($LastIsPostQuantum -and $_ -eq 12)
                @{ 'Request.RequestID' = $_; 'CertificateTemplate' = 'PQC-WebServer'; 'Request.RequesterName' = 'CORP\app07$'; 'CommonName' = ('app{0}' -f $_); 'NotBefore' = [datetime]'2026-01-01'; 'NotAfter' = [datetime]'2028-01-01'
                    'SerialNumber' = ('{0:x2}' -f $_); 'Request.Disposition' = 20; 'PublicKeyAlgorithm' = $(if ($pq) { '2.16.840.1.101.3.4.3.18' } else { '1.2.840.113549.1.1.1' }); 'PublicKeyLength' = $(if ($pq) { 15616 } else { 2048 }) } }) }
    # One run: the estate, its one issuing CA read by the product with a row limit (or cancelled after a number of pages), then analysed.
    $script:Run = {
        param([int]$MaxRows = 50, [int]$CancelAfter = 0, [bool]$LastIsPostQuantum = $true)
        $e = & $script:Estate
        $inv = $e.Discovery.Inventory
        $script:S = @{ Table = (& $script:Table $LastIsPostQuantum); Calls = 0; CancelAfter = $CancelAfter; View = $script:View; Reader = (InModuleScope MspkiHealthCheck { $script:MspkiIssuedDbReader }) }; $st = $script:S
        Mock -ModuleName MspkiHealthCheck Invoke-MspkiIssuedCertificatePage {
            param($Config, $AfterId, $PageSize, $TimeoutSeconds)
            if ($st.Calls -gt 20) { throw 'the reader asked for more than 20 pages of 12 rows' }
            $st.Calls++
            $rows = $(if ($st.CancelAfter -gt 0) { 4 } else { $PageSize })
            [pscustomobject]@{ Completed = $true; TimedOut = $false; Errors = @(); ElapsedMs = 1; Result = (& $st.Reader $Config $AfterId $rows (& $st.View $st.Table)) }
        }.GetNewClosure()
        Mock -ModuleName MspkiHealthCheck Test-MspkiCancelled { ($st.CancelAfter -gt 0 -and $st.Calls -ge $st.CancelAfter) }.GetNewClosure()
        $only = [pscustomobject]@{ EnterpriseCAs = @($inv.EnterpriseCAs | Where-Object { $_.Name -eq 'Example-PQC-Sub-CA' }); Templates = $inv.Templates }
        $a = InModuleScope MspkiHealthCheck -Parameters @{ D = [pscustomobject]@{ Inventory = $only }; M = $MaxRows } { param($D, $M) Invoke-MspkiIssuedCertificateAnalysis -Discovery $D -MaxRows $M }
        $inv | Add-Member -NotePropertyName IssuedCertificates -NotePropertyValue $a.Summary -Force
        # A web server this run saw, with an ordinary certificate: the other half of stage 4 is read.
        $tls = & $script:Load 'rsa3072-root.cer'
        InModuleScope MspkiHealthCheck -Parameters @{ C = $tls } { param($C) Add-MspkiCryptoSighting -Touchpoint 'TLS' -Address 'https://web01.corp.example.test/' -Certificate $C }
        $r = & $script:Analyze $e
        [pscustomobject]@{ CA = $a.Summary.CAs[0]; Model = $r.Model; Line = @(@($r.Model.Stages | Where-Object Number -eq 4)[0].Criteria)[0]; Cover = @($r.Model.Coverage | Where-Object Touchpoint -eq 'Issued certificates')[0] }
    }
}

Describe 'C4-02: a cut-short read of issued certificates' {
    It 'with the limit at 5 of 12 the last certificate is not read: "could not check", with the CA, the number and the reason' {
        $x = & $script:Run -MaxRows 5
        $x.CA.Status | Should -Be 'Truncated'; $x.CA.Summary.Total | Should -Be 5
        ($null -eq $x.Line.Met) | Should -BeTrue
        $x.Line.Evidence | Should -Match 'Example-PQC-Sub-CA: only the first 5 were read \(the row limit of this run\), so its newest certificates are not counted'
        $x.Line.Evidence | Should -Not -Match '(?i)truncated|capped'
    }
    It 'its coverage is "partly read", never "Read", in the model, on the page and in the report' {
        $x = & $script:Run -MaxRows 5
        $x.Cover.State | Should -Be 'Partial'
        $x.Cover.Detail | Should -Match 'Example-PQC-Sub-CA: only the first 5 were read'
        $page = Get-MspkiGuiQuantumCoverage -Model $x.Model
        $row = @($page.Rows | Where-Object Touchpoint -eq 'Issued certificates')[0]
        $row.Pill.Text | Should -Be 'Partly read'
        $page.Partial | Should -BeTrue
        $page.Summary | Should -Match '1 place was read only in part'
        $page.Summary | Should -Not -Match '^Every place'
    }
    It 'with the limit at 50 the same CA gives its post-quantum certificate: met, and read' {
        $x = & $script:Run -MaxRows 50
        $x.CA.Status | Should -Be 'Read'; $x.CA.Summary.Total | Should -Be 12
        $x.Line.Met | Should -BeTrue
        $x.Cover.State | Should -Be 'Read'
    }
    It 'with all 12 read and none post-quantum: "not met", because now it is known' {
        $x = & $script:Run -MaxRows 50 -LastIsPostQuantum $false
        $x.Line.Met | Should -BeFalse; ($null -eq $x.Line.Met) | Should -BeFalse
        $x.Cover.State | Should -Be 'Read'
    }
    It 'a read that was cancelled says so: "could not check", and partly read' {
        $x = & $script:Run -CancelAfter 1
        $x.CA.Status | Should -Be 'Cancelled'; $x.CA.Summary.Total | Should -Be 4
        ($null -eq $x.Line.Met) | Should -BeTrue
        $x.Line.Evidence | Should -Match 'Example-PQC-Sub-CA: the read was cancelled after 4 certificate\(s\)'
        $x.Cover.State | Should -Be 'Partial'
    }
    It 'a certificate seen in the part that was read is still proof: met' {
        $x = & $script:Run -MaxRows 12 -LastIsPostQuantum $true
        $x.Line.Met | Should -BeTrue
    }
}