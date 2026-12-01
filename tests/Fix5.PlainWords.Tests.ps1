# FIX-5 B6: no engine words in a text a user reads. Finding messages and run limits name no COM class, WMI provider, internal class
# of this tool or raw value; that detail stays in the evidence and in the run log (technical by nature). GUI-2 saw them in the run
# limits and in some messages (the CA database reader); the rest was found by this scan. Red on the old wording, then green.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Banned = 'CertificateAuthority\.(View|Request)|StdRegProv|COM class|UnreachableReference|HistoricalReference|StaleReferenceCandidate|ActiveConfirmed|CurrentReference\b|Lead cap|\bLead L\d'
    # Every line in the engine that sets a finding message or a run limit (log lines are the run log: technical detail, not scanned).
    $script:Lines = @(foreach ($f in Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src') -Recurse -Filter '*.ps1' | Where-Object { $_.FullName -notmatch '\\Gui\\' }) {
            $n = 0
            foreach ($l in [System.IO.File]::ReadAllLines($f.FullName)) {
                $n++
                if ($l -match 'Write-MspkiLog' -or $l -match '^\s*#') { continue }
                if ($l -match '-Message\s+[\(''"]|Add-MspkiRunLimit\s+-Text|\$msg\s*=|\$why\s*=') { [pscustomobject]@{ File = $f.Name; Line = $n; Text = $l } }
            } })
}

Describe 'B6: plain words in finding messages and run limits' {
    It 'scans a meaningful number of message lines' { $script:Lines.Count | Should -BeGreaterThan 200 }
    It 'names no COM class, WMI provider or internal class of this tool' {
        # Only the quoted text of each line is a message: variable names and format arguments are not read by anyone.
        $hits = @($script:Lines | Where-Object { @([regex]::Matches($_.Text, "'(?:[^']|'')*'") | Where-Object { $_.Value -match $script:Banned }).Count -gt 0 } | ForEach-Object { '{0}:{1}' -f $_.File, $_.Line })
        $hits | Should -BeNullOrEmpty
    }
    It 'the CA-side settings Pass says what is clean in words; the raw flag values are evidence' {
        $f = InModuleScope MspkiHealthCheck {
            $ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; Properties = $null }
            $c = [pscustomobject]@{ Outcome = 'Read'; HostName = 'sub-ca01.pki.example.test'; Detail = ''; PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'
                AuditFilterRead = $true; AuditFilter = 127; EditFlagsRead = $true; EditFlags = 0x11014E; InterfaceFlagsRead = $true; InterfaceFlags = 0x641
                DisableExtensionListRead = $true; DisableExtensionList = @(); SecurityRead = $false; Security = $null }
            @(Test-MspkiCaConfiguration -CA $ca -Configuration $c | Where-Object { $_.Status -eq 'Pass' })[0] }
        $f | Should -Not -BeNullOrEmpty
        $f.Message | Should -Not -Match '0x[0-9A-Fa-f]{2,}'
        ($f.Evidence -join "`n") | Should -Match '0x11014E'
    }
}
