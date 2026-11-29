# Shared fixtures for the batch 2 tests (coverage, score and band honesty, headline consistency). example.test only.
# The lab shape of test round 0: two Enterprise CAs that refused this account, their CRLs checked in Active Directory, the template review
# done, NDES evidence from the CA database not read. FullFindings is the same estate when every check ran.

$script:F = {
    param([string]$Id, [string]$Cat, [string]$Status, [string]$Code = 'OK', [string]$Target = '', [string]$Msg = 'x', [string[]]$Src = @('t'), [string[]]$Ev = @(), [string]$Sev = 'None')
    [pscustomobject]@{ Id = $Id; Category = $Cat; Status = $Status; Severity = $Sev; StatusCode = $Code; Target = $Target; Message = $Msg; Sources = $Src
        Evidence = $Ev; Confidence = 'Confirmed'; EntityIds = @(); Notes = ''; Role = ''; Endpoint = ''; RelatedCA = '' }
}
$script:Ok = { param([string]$M) [pscustomobject]@{ Method = $M; Outcome = 'Success'; Detail = ''; ElapsedMs = 1 } }
$script:RunInfo = {
    param([bool]$Completed = $true, [string]$Skip = 'False')
    [pscustomobject]@{ Completed = $Completed; Parameters = [pscustomobject]@{ SkipNetwork = $Skip }
        Methods = @((& $script:Ok 'AD:PublicKeyServices'), (& $script:Ok 'AD:NTAuthCertificates'), (& $script:Ok 'AD:CertificationAuthorities:cACertificate'),
            [pscustomobject]@{ Method = 'AD:CertificateTemplates:pKICertificateTemplate'; Outcome = 'Success'; Detail = '43 template(s), 0 without a readable security descriptor'; ElapsedMs = 1 }) }
}
$script:Inv = {
    [pscustomobject]@{ AdRead = $true; AdReadIssue = ''; TemplatesRead = $true
        EnterpriseCAs = @(
            [pscustomobject]@{ Name = 'Example Root CA'; CommonName = 'Example Root CA'; Config = 'ca01.corp.example.test\Example Root CA'; CertificateThumbprints = @('AA') },
            [pscustomobject]@{ Name = 'Example Issuing CA'; CommonName = 'Example Issuing CA'; Config = 'ca02.corp.example.test\Example Issuing CA'; CertificateThumbprints = @('BB') }) }
}
$script:FullFindings = {
    @(
        (& $script:F 'H1' 'Hierarchy' 'Pass' -Msg 'Chain of Example Root CA is complete and every signature verifies.')
        (& $script:F 'H2' 'Hierarchy' 'Pass' -Msg 'Chain of Example Issuing CA is complete and every signature verifies.')
        (& $script:F 'C1' 'CRL' 'Pass' -Target 'CN=Example Root CA, DC=corp, DC=example, DC=test')
        (& $script:F 'C2' 'CRL' 'Pass' -Target 'CN=Example Issuing CA, DC=corp, DC=example, DC=test')
        (& $script:F 'O1' 'OCSP' 'Pass')
        (& $script:F 'A1' 'AIA' 'Pass')
        (& $script:F 'D1' 'CDP' 'Pass')
        (& $script:F 'I1' 'Identity' 'Information')
        (& $script:F 'T1' 'Template' 'Pass' -Target 'Certificate Templates' -Msg 'Reviewed 43 template(s) (24 published): 0 review finding(s).' -Ev @('Patterns evaluated: ESC1, ESC2, ESC3, ESC4, ESC9, ESC13. Each needs every one of its conditions.'))
        (& $script:F 'W1' 'WebEnrollment' 'Information')
        (& $script:F 'E1' 'CES' 'NotApplicable')
        (& $script:F 'N1' 'NDES' 'Information')
        (& $script:F 'IC' 'IntuneConnector' 'NotApplicable')
        (& $script:F 'S1' 'StaleRef' 'Information')
        (& $script:F 'K1' 'ADContainer' 'Pass')
    )
}
$script:LabFindings = {
    @(& $script:FullFindings) + @(
        (& $script:F 'X1' 'CA' 'Skipped' 'PERMISSION_DENIED' 'Example Root CA' 'The CA host ca01 turned down this account.' @('AD:EnrollmentServices', 'CA:GetCAProperty'))
        (& $script:F 'X2' 'CA' 'Skipped' 'PERMISSION_DENIED' 'Example Issuing CA' 'The CA host ca02 turned down this account.' @('AD:EnrollmentServices', 'CA:GetCAProperty'))
        (& $script:F 'X3' 'NDES' 'Skipped' 'NOT_APPLICABLE' 'Example Root CA' 'The CA database was not read.' @('CA:CertificateAuthority.View', 'AD:EnrollmentServices'))
        (& $script:F 'X4' 'NDES' 'Skipped' 'NOT_APPLICABLE' 'Example Issuing CA' 'The CA database was not read.' @('CA:CertificateAuthority.View', 'AD:EnrollmentServices'))
    )
}
$script:Cov = { param($Findings, $Ri = (& $script:RunInfo), $Inv = (& $script:Inv)) Get-MspkiRunCoverage -Findings @($Findings) -RunInfo $Ri -Inventory $Inv }
$script:AreaOf = { param($c, [string]$k) @($c.Areas | Where-Object { $_.Key -eq $k })[0] }
