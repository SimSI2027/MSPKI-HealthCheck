# BUILD-3 Part D (C3-17, D12): key-based renewal through a renewal-only client-certificate CES needs the CA to accept renewals on behalf
# of another subject (policy flag EDITF_ENABLERENEWONBEHALFOF). With the flag gone every key-based renewal fails at the CA, and the
# product, which reads the CA's edit flags for ESC6 with administrator rights, said nothing. The 5th line of a msPKI-Enrollment-Servers
# value ("allow key-based renewal") is now parsed as well.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:sd = { param([string]$Sddl) $raw = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList $Sddl; $b = New-Object byte[] ($raw.BinaryLength); $raw.GetBinaryForm($b, 0); return , $b }
    $script:kbr = "1`n8`n1`nhttps://enroll.corp.example.test/Example-Sub-CA2_CES_Certificate/service.svc/CES`n1"
    $script:mkCa = {
        param([string[]]$Values)
        $es = @($Values | ForEach-Object { InModuleScope MspkiHealthCheck -Parameters @{ V = $_ } { param($V) ConvertFrom-MspkiEnrollmentServerValue -Value $V } })
        [pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'; Config = 'sub-ca02.corp.example.test\Example-Sub-CA2'; Properties = $null; EnrollmentServers = $es }
    }
    $script:cfg = {
        param([int64]$EditFlags)
        [pscustomobject][ordered]@{ CA = 'Example-Sub-CA2'; HostName = 'sub-ca02.corp.example.test'; Outcome = 'Read'; Detail = ''; ActiveCa = 'Example-Sub-CA2'
            AuditFilter = [int64]127; AuditFilterRead = $true; AuditFilterMissing = $false; InterfaceFlags = [int64]0x641; InterfaceFlagsRead = $true
            PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'; EditFlags = $EditFlags; EditFlagsRead = $true
            DisableExtensionList = @(); DisableExtensionListRead = $true; Security = (& $script:sd 'O:BAG:BAD:(A;;0x200;;;AU)(A;;0x3;;;BA)'); SecurityRead = $true; ElapsedMs = 10 }
    }
    $script:judge = { param($Ca, $C) @(InModuleScope MspkiHealthCheck -Parameters @{ CA = $Ca; C = $C } { param($CA, $C) Test-MspkiCaConfiguration -CA $CA -Configuration $C }) }
}

Describe 'C3-17: key-based renewal published for a CA that does not accept renewals on behalf of others' {
    It 'parses the key-based-renewal line of msPKI-Enrollment-Servers' {
        $v = InModuleScope MspkiHealthCheck -Parameters @{ V = $script:kbr } { param($V) ConvertFrom-MspkiEnrollmentServerValue -Value $V }
        $v.KeyBasedRenewal | Should -BeTrue
        $v.RenewalOnly | Should -BeTrue
    }
    It 'is a Warning when the flag is off, naming the CES address and the flag' {
        $f = & $script:judge (& $script:mkCa @($script:kbr)) (& $script:cfg ([int64]0x11014e))
        $w = @($f | Where-Object { $_.Message -match 'key-based renewal' -and $_.Status -eq 'Warning' })
        $w.Count | Should -Be 1
        $w[0].Message | Should -Match 'EDITF_ENABLERENEWONBEHALFOF'
        ($w[0].Evidence -join ' ') | Should -Match 'Example-Sub-CA2_CES_Certificate'
        (InModuleScope MspkiHealthCheck -Parameters @{ F = $w[0] } { param($F) (Get-MspkiFindingDiagnosis -Finding $F).Topic }) | Should -Be 'CA_KBR_FLAG_MISSING'
    }
    It 'is part of the clean summary when the flag is on' {
        $f = & $script:judge (& $script:mkCa @($script:kbr)) (& $script:cfg ([int64]0x411014e))
        @($f | Where-Object { $_.Status -eq 'Warning' }).Count | Should -Be 0
        @($f | Where-Object { $_.Status -eq 'Pass' -and $_.Message -match 'key-based renewal' }).Count | Should -Be 1
    }
    It 'says nothing about key-based renewal when no CES publishes it' {
        $f = & $script:judge (& $script:mkCa @("1`n2`n0`nhttps://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES`n0")) (& $script:cfg ([int64]0x11014e))
        @($f | Where-Object { $_.Message -match 'key-based renewal' }).Count | Should -Be 0
    }
}
