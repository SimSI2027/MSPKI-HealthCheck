# Seen in the lab: two minutes after a CRL had run out, the health check called it "expiring, 102.6 % of its lifetime used", with severity None and "it is simply late in its cycle" as the
# first cause. The time left was rounded before it was judged.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:ca = New-TestCertificate -Subject 'CN=Example-Sub-CA'
    $script:Judge = {
        param([double]$HoursBefore, [double]$HoursValid)
        InModuleScope MspkiHealthCheck -Parameters @{ B = (New-TestCrl -Issuer $script:ca -HoursBefore $HoursBefore -HoursValid $HoursValid); C = $script:ca.Public } {
            param($B, $C)
            Reset-MspkiLeadRegistry; $u = 'ldap:///CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=example,DC=test?certificateRevocationList?base?objectClass=cRLDistributionPoint'; $lead = Add-MspkiLead -Url $u -Kind 'CDP' -Source 'Test' -Trust 'Verified'; if ($null -eq $lead) { $lead = @(Get-MspkiLead)[0] }
            Test-MspkiCrlHealth -Record ([pscustomobject]@{ Url = $u; Lead = $lead; Crl = (ConvertFrom-MspkiCrl -Bytes $B); ExpectedIssuer = @(); ReviewOnly = $false; ReviewReason = '' }) -Certificates @($C)
        }
    }
}
Describe 'a CRL around the minute it runs out' {
    It 'two minutes after its end it has expired' { $f = & $script:Judge (36 + 2 / 60) 36; "$($f.Status) $($f.StatusCode) $($f.Severity)" | Should -Be 'Critical OBJECT_EXPIRED High' }
    It 'two minutes before its end it is still valid, and the severity says how near the outage is' { $f = & $script:Judge (36 - 2 / 60) 36; "$($f.Status) $($f.StatusCode) $($f.Severity)" | Should -Be 'Critical OBJECT_EXPIRING Medium' }
    It 'a warning about its lifetime has a severity too' { $f = & $script:Judge 145 168; "$($f.Status) $($f.StatusCode) $($f.Severity)" | Should -Be 'Warning OBJECT_EXPIRING Low' }
    It 'a fresh one passes without a severity' { $f = & $script:Judge 24 168; "$($f.Status) $($f.StatusCode) $($f.Severity)" | Should -Be 'Pass OK None' }
}