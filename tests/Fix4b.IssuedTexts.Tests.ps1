# FIX-4 of 2026-12-14 (CHECK-4 C4-04): what the product says it reads from a CA's database is what it reads. The list is the code's own column
# list, so a new column without its words fails here. And the weak-today cryptography check is in the user documents and the changelog.
BeforeDiscovery {
    $texts = @(
        @{ Where = 'the run option in the window'; File = 'src\Gui\MainWindow.xaml'; Pattern = '(?s)x:Name="ChkIssued".*?</StackPanel>' }
        @{ Where = 'the help of the entry script'; File = 'Invoke-MspkiHealthCheck.ps1'; Pattern = '(?s)\.PARAMETER IncludeIssuedCertificates.*?\.PARAMETER ' }
        @{ Where = 'REQUIREMENTS IC-01'; File = 'docs\REQUIREMENTS.md'; Pattern = '(?m)^\| IC-01 \|.*$' }
        @{ Where = 'the user guide'; File = 'docs\USER-GUIDE.md'; Pattern = '(?s)- \*\*Issued certificates\*\*.*?- \*\*Addresses' }
    )
    $weak = @(
        @{ File = 'README.md'; Pattern = '(?s)^.*$' }
        @{ File = 'docs\USER-GUIDE.md'; Pattern = '(?s)^.*$' }
        @{ File = 'docs\CHANGELOG.md'; Pattern = '(?s)## Unreleased.*?(?=\r?\n## )' }
    )
}
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Part = { param([string]$File, [string]$Pattern)
        $t = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $File), [System.Text.Encoding]::UTF8)
        $m = [regex]::Match($t, $Pattern); $m.Success | Should -BeTrue -Because $File
        ($m.Value -replace '\s+', ' ') }
    # The words for each column of the CA database; a validity is two columns.
    $script:Word = @{ 'Request.RequestID' = 'request id'; 'CertificateTemplate' = 'template'; 'Request.RequesterName' = 'requester'; 'CommonName' = 'common name'; 'NotBefore' = 'validity|valid from'; 'NotAfter' = 'validity|valid to'
        'SerialNumber' = 'serial number'; 'Request.Disposition' = 'status'; 'PublicKeyAlgorithm' = 'key algorithm'; 'PublicKeyLength' = 'key algorithm and length' }
}

Describe 'C4-04: the texts name everything the reader of issued certificates reads' {
    It '<Where> names every column, and that no certificate and no key is read' -ForEach $texts {
        $t = & $script:Part $File $Pattern
        $columns = @(InModuleScope MspkiHealthCheck { $script:MspkiIssuedColumns })
        $columns.Count | Should -Be 10
        foreach ($c in $columns) {
            $script:Word.ContainsKey($c) | Should -BeTrue -Because ('every column needs its words: ' + $c)
            $t | Should -Match ('(?i)' + $script:Word[$c]) -Because $c
        }
        $t | Should -Match '(?i)never a certificate'
    }
    It 'the quantum guide and the user guide no longer say that issued certificates are not counted by algorithm' {
        foreach ($f in 'docs\USER-GUIDE.md', 'docs\HOWTO\quantum-readiness.md') {
            $t = & $script:Part $f '(?s)^.*$'
            $t | Should -Not -Match '(?i)does not yet count issued certificates|not read yet is listed in `docs/PQC-COVERAGE\.md`: issued-certificate counts' -Because $f
            $t | Should -Match '(?i)issued[^.]{0,120}outside the pilot|outside the pilot[^.]{0,200}issued' -Because ('stage 4 also counts what the CAs issued: ' + $f)
            $t | Should -Match '(?i)every (stage|one) before it' -Because $f
        }
    }
}

Describe 'C4B-04: the page "Issued certificates" and its details pane name every column the reader reads' {
    BeforeAll {
        foreach ($g in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $g)) }
        # The inventory shape of a real run with the option off: Requested false, no CA rows (as results.json carries it).
        $inv = [pscustomobject]@{ IssuedCertificates = [pscustomobject]@{ Requested = $false; CAs = @() } }
        $script:IssuedView = Get-MspkiGuiIssuedView -Inventory $inv
        $script:IssuedPane = Get-MspkiGuiIssuedStatePane -View $script:IssuedView
        $script:Columns = @(InModuleScope MspkiHealthCheck { $script:MspkiIssuedColumns })
    }
    It '<Where> names every column, and that no certificate and no key is read' -ForEach @(
        @{ Where = 'the main text of the page' }
        @{ Where = 'the details pane, "What the option reads"' }
    ) {
        if ($Where -like 'the main text*') { $t = [string]$script:IssuedView.Text }
        else { $t = [string](@($script:IssuedPane.Sections | Where-Object { $_.Title -eq 'What the option reads' })[0]).Text }
        $t | Should -Not -BeNullOrEmpty
        $script:Columns.Count | Should -Be 10
        foreach ($c in $script:Columns) { $t | Should -Match ('(?i)' + $script:Word[$c]) -Because $c }
        $t | Should -Match '(?i)never reads a certificate, a request or a key'
    }
}

Describe 'C4-04: the weak-today check is in the user documents' {
    It '<File> says what it checks' -ForEach $weak {
        $t = & $script:Part $File $Pattern
        $t | Should -Match '(?i)weak today'
        foreach ($w in 'SHA-1 or MD5', 'RSA[^.]{0,20} under 2048 bits', 'curves?[^.]{0,20} under 256 bits', 'DSA', 'CA certificate', 'published template') { $t | Should -Match ('(?i)' + $w) -Because $w }
    }
}