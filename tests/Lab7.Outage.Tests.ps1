# LAB-7: one server is off, and the user must read that first. The findings come from a real run made while an online root CA (also the OCSP
# responder) had been switched off for six days (tests\fixtures\outage-one-server-off.json, generic names; the links and causes were taken
# out, so the product's own code makes them here). Before: five separate actions, the first "A CRL has expired", a firewall named as the most
# likely cause, and a CRL of the root called a CRL of the subordinate CA.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiState.ps1', 'GuiMission.ps1')) { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:Load = {
        param([scriptblock]$Change)
        $fs = @((Get-Content (Join-Path $PSScriptRoot 'fixtures\outage-one-server-off.json') -Raw -Encoding UTF8 | ConvertFrom-Json).Findings)
        if ($Change) { & $Change $fs }
        InModuleScope MspkiHealthCheck -Parameters @{ Fs = $fs } { param($Fs) [void](Add-MspkiFindingDiagnosis -Findings $Fs) }
        , $fs
    }
    $script:By = { param($Fs, [string]$Id) @($Fs | Where-Object { $_.Id -eq $Id })[0] }
    $script:Ev = { param($F) @($F.Evidence) -join "`n" }
    $script:Root = { param($Fs, [string]$Id)
        $seen = @{}; $x = & $script:By $Fs $Id
        while ($x.PSObject.Properties['FollowsFrom'] -and [string]$x.FollowsFrom -and -not $seen.ContainsKey($x.Id)) { $seen[$x.Id] = 1; $x = & $script:By $Fs ([string]$x.FollowsFrom) }
        $x.Id }
    $script:fs = & $script:Load
}

Describe 'LAB-7: a server that answers on no port is the first thing the user reads' {
    It 'the finding of the CA host names every port that was tried and leads with "switched off", because its CRLs ran out' {
        $f = & $script:By $script:fs 'F0014'
        $f.Diagnosis.Topic | Should -Be 'PKI_HOST_SILENT'
        (& $script:Ev $f) | Should -Match 'Linked: root-ca01\.corp\.example\.test answered on none of the ports this run tried \(TCP 135, 445, 80 and 443\)'
        @($f.Diagnosis.Causes)[0].Id | Should -Be 'host-off'
        @($f.Diagnosis.Causes)[0].Supported | Should -BeFalse -Because 'a retired server and a cut path look the same from here (D114)'
        $f.Diagnosis.Conclusion | Should -Be 'SeveralFit'; $f.Diagnosis.QuickLook | Should -Match '^Look at the server itself'
        @($f.Diagnosis.Causes | ForEach-Object Id) | Should -Contain 'path-filtered' -Because 'the run cannot rule it out'
    }
    It 'a CRL is linked to the CA that issued it, never to a CA that only uses it' {
        foreach ($id in 'F0108', 'F0117') {
            (& $script:Ev (& $script:By $script:fs $id)) | Should -Match 'the CA that issues this CRL, Example-Root-CA, could not be reached'
            (& $script:Ev (& $script:By $script:fs $id)) | Should -Not -Match 'the CA that issues this CRL, Example-Sub-CA'
        }
        (& $script:Ev (& $script:By $script:fs 'F0015')) | Should -Not -Match 'a CRL of this CA has expired'
        (& $script:Ev (& $script:By $script:fs 'F0015')) | Should -Match 'a CRL of this CA is past its next-publish time \(finding F0119\)'
        (& $script:Ev (& $script:By $script:fs 'F0015')) | Should -Match 'Linked: a CRL of the issuing CA .* is not usable in this run: OBJECT_EXPIRED \(finding F0108\)'
    }
    It 'every finding that follows from the server says from which finding it follows, and all lead to the server' {
        (& $script:By $script:fs 'F0091').FollowsFrom | Should -Be 'F0014' -Because 'its OCSP address is on the same silent server'
        foreach ($id in 'F0108', 'F0117') { (& $script:By $script:fs $id).FollowsFrom | Should -Be 'F0014' -Because $id }
        (& $script:By $script:fs 'F0015').FollowsFrom | Should -Be 'F0108' -Because 'the service stopped with "revocation server offline" and the issuer''s CRL has expired'
        foreach ($id in 'F0119', 'F0124') { (& $script:By $script:fs $id).FollowsFrom | Should -Be 'F0015' -Because $id }
        (& $script:By $script:fs 'F0197').FollowsFrom | Should -Be 'F0108'
        foreach ($id in 'F0015', 'F0091', 'F0108', 'F0117', 'F0119', 'F0124', 'F0197') { & $script:Root $script:fs $id | Should -Be 'F0014' -Because $id }
        foreach ($id in 'F0194', 'F0196', 'F0198', 'F0200') { (& $script:By $script:fs $id).PSObject.Properties['FollowsFrom'] | Should -BeNullOrEmpty -Because 'the LDAP-only design is a fault of its own' }
    }
    It 'the Overview leads with the server and marks what follows from it' {
        $a = Get-MspkiGuiNextAction -Findings $script:fs -Max 100
        $a.Items[0].Title | Should -Be 'The server root-ca01.corp.example.test does not answer at all'
        $a.Items[0].Tag | Should -Be 'F0014'
        $a.Items[0].Cause | Should -Match '^Several causes fit\. One look decides: Look at the server itself .*Off or hanging: switch it on'
        $a.Items[0].Explains | Should -Be 5
        foreach ($t in 'A CRL has expired', 'Certificate Services is not running on the CA host', 'An OCSP URL does not answer', 'The CA has not published a new CRL on time') {
            $x = @($a.Items | Where-Object { $_.Title -like ($t + '*') })
            $x.Count | Should -Be 1 -Because $t
            $x[0].Title | Should -Be ($t + ' (follows from action 1)')
            $x[0].RowTip | Should -Match 'Repair action 1 first'
            $x[0].AccessibleName | Should -Match 'follows from action 1'
        }
        @($a.Items | Where-Object { $_.Title -match 'only over LDAP' })[0].Title | Should -Not -Match 'follows from'
        $h = Get-MspkiGuiHeadline -Actions $a -Score $null
        $h | Should -Match 'Most urgent: The server root-ca01\.corp\.example\.test does not answer at all\. 5 of the others follow from it'
        (Split-MspkiGuiHeadline -Text $h).Title | Should -Match 'does not answer at all\.$'
    }
}

Describe 'LAB-7: the only address of a list that failed is not called "a failing URL before a working one"' {
    It 'has its own topic, and names the reason of the address itself' {
        $f = & $script:By $script:fs 'F0197'
        $f.Diagnosis.Topic | Should -Be 'NO_ADDRESS_WORKS'
        $f.Diagnosis.Title | Should -Not -Match 'before a working'
        (& $script:Ev $f) | Should -Match 'Linked: the address in place 1 fails because of its own finding F0108 \(OBJECT_EXPIRED\)'
        @($f.Diagnosis.Causes)[0].Id | Should -Be 'object-expired'
        @($f.Diagnosis.Causes)[0].Supported | Should -BeTrue
    }
}

Describe 'LAB-7: what looks the same but is something else keeps its own words' {
    It 'one port of the host answers: a path problem, not a silent server' {
        $fs = & $script:Load { param($x) $f = & $script:By $x 'F0091'; $f.TcpStatus = 'Pass'; $f.StatusCode = 'HTTP_500'; $f.HttpStatus = 'Fail'; $n = & $script:By $x 'F0159'; $n.Evidence = [string[]]@($n.Evidence -replace 'TCP 80: TIMEOUT', 'TCP 80: Pass') }
        (& $script:By $fs 'F0014').Diagnosis.Topic | Should -Be 'NETWORK_TIMEOUT'
        (& $script:By $fs 'F0091').PSObject.Properties['FollowsFrom'] | Should -BeNullOrEmpty
    }
    It 'silent from here, but its CRLs are current: the path is named first, "switched off" is not claimed as observed' {
        $fs = & $script:Load { param($x) foreach ($id in 'F0108', 'F0117') { $f = & $script:By $x $id; $f.Status = 'Pass'; $f.StatusCode = 'OK'; $f.Severity = 'None'; $f.Message = $f.Message -replace ' has expired \(.*$', ': 12.9% of its lifetime used, 140 h left.' } }
        $f = & $script:By $fs 'F0014'
        $f.Diagnosis.Topic | Should -Be 'PKI_HOST_SILENT'
        (& $script:Ev $f) | Should -Match 'Linked: the CRLs of this CA are current \(finding F0108\)'
        @($f.Diagnosis.Causes)[0].Id | Should -Be 'path-filtered'
        @($f.Diagnosis.Causes | Where-Object { $_.Id -eq 'host-off' })[0].Supported | Should -BeFalse
    }
    It 'a CA service that stopped for another reason does not follow from the CRL' {
        $fs = & $script:Load { param($x) $f = & $script:By $x 'F0015'; $f.Evidence = [string[]]@($f.Evidence -replace 'stopped with the service-specific exit code 0x80092013 \(the revocation server was offline\)', 'stopped with exit code 0 (a normal stop)') }
        (& $script:By $fs 'F0015').PSObject.Properties['FollowsFrom'] | Should -BeNullOrEmpty
        (& $script:By $fs 'F0119').FollowsFrom | Should -Be 'F0015' -Because 'its own CRL is late because it is stopped'
    }
    It 'running it twice adds nothing' {
        $before = ($script:fs | ForEach-Object { & $script:Ev $_ }) -join "`n"
        InModuleScope MspkiHealthCheck -Parameters @{ Fs = $script:fs } { param($Fs) Add-MspkiFindingCorrelation -Findings $Fs } | Should -Be 0
        (($script:fs | ForEach-Object { & $script:Ev $_ }) -join "`n") | Should -Be $before
    }
}
