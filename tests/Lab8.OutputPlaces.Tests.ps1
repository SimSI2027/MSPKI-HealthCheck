# Where the output goes, tried on a real computer: a folder that cannot be used gave a raw system message (and for a missing drive a red error block); in a very deep
# folder the CA certificate files were silently missing; a results file that could not be written (a full disk) was still announced with its path. And -SkipNetwork,
# the user's own choice, ended with "incomplete" although the exit-code rules say that a chosen skip does not.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:try = { param([string]$Root) InModuleScope MspkiHealthCheck -Parameters @{ R = $Root } { param($R) try { [void](New-MspkiOutputFolder -Root $R); '' } catch { $_.Exception.Message } } }
    $script:free = { $used = @([IO.DriveInfo]::GetDrives() | ForEach-Object { $_.Name.Substring(0, 1) }); @('Q', 'R', 'T', 'U', 'V', 'W', 'X', 'Y' | Where-Object { $used -notcontains $_ })[0] }
}

Describe 'An output folder that cannot be used' {
    It 'is a file: one plain sentence' {
        $f = Join-Path $TestDrive 'a-file.txt'; [IO.File]::WriteAllText($f, 'x')
        & $script:try $f | Should -Be ('The output folder {0} cannot be used: it is a file, not a folder. Nothing was checked and nothing was written. Choose another output folder and start again.' -f $f)
    }
    It 'is on a drive that is not there: the same sentence, and no error record before it' {
        $d = (& $script:free) + ':\nowhere'
        $Error.Clear()
        & $script:try $d | Should -Match ('cannot be used: the drive or share {0} cannot be reached\. Nothing was checked' -f [regex]::Escape($d.Substring(0, 3)))
        @($Error | Where-Object { $_.FullyQualifiedErrorId -match 'DriveNotFound|ParameterArgumentValidationErrorNullNotAllowed' }).Count | Should -Be 0
    }
    It 'may not be written to by this account' {
        $p = Join-Path $TestDrive 'locked'; [void][IO.Directory]::CreateDirectory($p)
        $me = [Security.Principal.WindowsIdentity]::GetCurrent().User
        $acl = Get-Acl -LiteralPath $p; $rule = New-Object Security.AccessControl.FileSystemAccessRule($me, 'CreateFiles,CreateDirectories', 'None', 'None', 'Deny'); $acl.AddAccessRule($rule); Set-Acl -LiteralPath $p $acl
        try { & $script:try $p | Should -Match 'cannot be used: this account may not create anything there\.' }
        finally { $acl = Get-Acl -LiteralPath $p; [void]$acl.RemoveAccessRule($rule); Set-Acl -LiteralPath $p $acl }
    }
    It 'is too deep for Windows' {
        & $script:try ('C:\' + ('a' * 100 + '\') * 3) | Should -Match 'cannot be used: its path is too long for Windows \(\d+ characters\)'
    }
    It 'the entry script prints that sentence and ends with 5' {
        $f = Join-Path $TestDrive 'b-file.txt'; [IO.File]::WriteAllText($f, 'x')
        $t = & powershell.exe -NoProfile -File (Join-Path $script:RepoRoot 'Invoke-MspkiHealthCheck.ps1') -OutputPath $f -SkipNetwork -NoOpen
        $LASTEXITCODE | Should -Be 5
        ($t -join ' ') | Should -Match 'it is a file, not a folder'
        ($t -join ' ') | Should -Not -Match 'Exception calling'
    }
}

Describe 'The CA certificate files in a deep folder' {
    It 'keep the whole path within 259 characters and stay apart by their thumbprint' {
        InModuleScope MspkiHealthCheck {
            $deep = 'C:\' + ('b' * 215)
            $a = Get-MspkiCertificateFileName -Folder $deep -Name 'Example-Issuing-Certification-Authority-2' -Thumbprint ('A1' * 20)
            $b = Get-MspkiCertificateFileName -Folder $deep -Name 'Example-Issuing-Certification-Authority-2' -Thumbprint ('B2' * 20)
            [IO.Path]::Combine($deep, $a).Length | Should -BeLessOrEqual 259
            $a | Should -Not -Be $b
            $a | Should -Match '^ca-certificate-E.*-A1A1A1A1\.cer$'
            Get-MspkiCertificateFileName -Folder 'C:\out' -Name 'Example-Sub-CA2' -Thumbprint ('A1' * 20) | Should -Be 'ca-certificate-Example-Sub-CA2-A1A1A1A1.cer'
            { Get-MspkiCertificateFileName -Folder ('C:\' + 'c' * 240) -Name 'x' -Thumbprint ('A1' * 20) } | Should -Throw '*path of the output folder is too long*'
        }
    }
}

Describe 'A results file that cannot be written' {
    BeforeAll {
        Mock -ModuleName MspkiHealthCheck Get-MspkiEnrollmentEvent { @() }
        Mock -ModuleName MspkiHealthCheck Invoke-MspkiDiscovery {
            [pscustomobject]@{ Findings = @(New-MspkiFinding -Category CA -Target 'Example CA' -Status 'Pass' -StatusCode 'OK' -Sources @('test') -Message 'mocked'); Certificates = @{}; CAProperties = @{}
                Inventory = [pscustomobject]@{ AdContext = [pscustomobject]@{ ForestDomains = @('corp.example.test'); TrustedDomains = @(); DomainController = ''; Forest = 'corp.example.test' }; EnterpriseCAs = @(); CACertificates = @(); Containers = @(); AdRead = $true; TemplatesRead = $true } }
        }
        # What .NET throws when the disk is full (ERROR_DISK_FULL, 0x80070070).
        Mock -ModuleName MspkiHealthCheck Export-MspkiJson { throw (New-Object System.IO.IOException('There is not enough space on the disk.', -2147024784)) }
        $script:R = Start-MspkiHealthCheck -OutputPath (Join-Path $TestDrive 'full') -TimeoutSeconds 1 -SkipNetwork
    }
    It 'gives no path to a file that is not there, says so as a finding, and is incomplete' {
        $script:R.ResultsPath | Should -BeNullOrEmpty
        $script:R.ExitCode | Should -Be 5
        $e = @($script:R.Findings | Where-Object { $_.Category -eq 'Run' -and $_.Target -eq 'results.json' })
        $e.Count | Should -Be 1
        $e[0].Status | Should -Be 'Error'
        $e[0].Message | Should -Match 'not enough space on the disk'
    }
    It 'the entry script has words for it' {
        [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'Invoke-MspkiHealthCheck.ps1')) | Should -Match 'could not be written \(see above\)'
    }
}

Describe '-SkipNetwork is a choice, not an incomplete run' {
    It 'an address that nobody fetched counts as skipped by choice only with the switch' {
        $code = { param([bool]$Skip) (InModuleScope MspkiHealthCheck -Parameters @{ S = $Skip } { param($S) Test-MspkiPublicationProtocol -IssuerName 'Example-Sub-CA2' -Kind 'CDP' -Urls @('http://pki.example.test/a.crl') -Sources @('test') -UrlOutcome @{} -SkipNetwork:$S }).StatusCode }
        & $code $true | Should -Be 'NOT_APPLICABLE'
        & $code $false | Should -Be 'NOT_TESTED'
    }
    It 'so does a group of another domain, and it keeps its explanation' {
        $f = @(InModuleScope MspkiHealthCheck {
                $ca = [pscustomobject]@{ Name = 'Example-Sub-CA2'; Host = 'sub-ca02.corp.example.test'; Domain = 'corp.example.test'; ComputerDN = 'CN=SUB-CA02,OU=PKI,DC=corp,DC=example,DC=test'; ComputerSid = 'S-1-5-21-1-2-3-1105'; Error = ''; Published = @(); TokenGroups = @(); DsTemplates = @() }
                $g = [pscustomobject]@{ Domain = 'branch.example.test'; Status = 'Error'; GroupDN = ''; Name = ''; Members = @(); Error = 'the run was made with -SkipNetwork, which contacts no domain controller but the selected one' }
                Test-MspkiCertPublishersMembership -CAs @($ca) -Groups @($g) } | ForEach-Object { $_ } | Where-Object { $_.Status -eq 'Skipped' })
        $f.Count | Should -Be 1
        $f[0].StatusCode | Should -Be 'NOT_APPLICABLE'
        $f[0].Message | Should -Match 'was not checked: the run was made with -SkipNetwork'
        InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiExitCode -Findings $F } | Should -Not -Be 5
    }
}