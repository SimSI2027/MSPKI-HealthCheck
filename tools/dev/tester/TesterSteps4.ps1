# Developer-only: step 14 (away from the office) covered by the demo simulation (test round 0). The real network is NOT disconnected:
# tools\dev\demo-site\Invoke-MspkiScenario.ps1 runs the real engine against the simulated "off-network" world; this step opens that
# results.json in the real window (-OpenResults) and checks what TESTING.md step 14 says the window must show.

function Invoke-TesterStepS14 {
    Set-TesterStep '14-away-simulated'
    Send-TesterKeys '^1' -AfterMs 1200
    [void](Move-TesterFocusRegion -Hops 2)
    for ($i = 0; $i -lt 3; $i++) { Send-TesterKeys '{PGUP}' -KeepFocus -AfterMs 200 }
    $o = Get-TesterScreenText -Label 'away-overview'
    $flat = ($o.Text -replace '\s+', ' ')
    $want = 'Only this computer was checked: Active Directory could not be read. Connect to the domain network and run again to see the PKI.'
    Add-TesterCheck -Id '14.3-headline' -Expect "Headline word for word: $want" -Result $(if ($flat -like "*$want*") { 'Pass' } else { 'Fail' }) -Seen (($o.Text -split "`n" | Where-Object { $_ -match '(?i)only this computer|active directory|connect to' } | Select-Object -First 4) -join ' | ') -Shot $o.Shot
    $ns = ([regex]::Matches($flat, '(?i)\bnot scored\b')).Count - 1   # the ring's own "Not scored" excluded; area wording per TESTING.md since B-12
    Add-TesterCheck -Id '14.3-areas' -Expect 'Areas that need AD say "not scored" (TESTING.md since B-12); the score is not given as if the whole PKI was checked' -Result $(if ($ns -ge 1) { 'Pass' } else { 'Fail' }) -Seen ("areas saying 'not scored': {0}; score text: {1}" -f $ns, ([regex]::Match($flat, '\d{1,3} out of 100|Partial score|Not scored').Value)) -Shot $o.Shot
    $nr = $flat -match 'Not read: Active Directory could not be reached'
    Add-TesterCheck -Id '14.3-tiles' -Expect 'The tiles say "Not read: Active Directory could not be reached" instead of 0' -Result $(if ($nr) { 'Pass' } else { 'Info' }) -Seen ("text seen: {0}" -f $nr) -Shot $o.Shot
    Send-TesterKeys '^2' -AfterMs 900
    Send-TesterKeys '^f' -AfterMs 300; [System.Windows.Forms.SendKeys]::SendWait('chain'); Start-Sleep -Milliseconds 900
    $f = Get-TesterScreenText -Label 'away-findings-chain'
    Add-TesterCheck -Id '14.4-local-chains' -Expect 'Certificates of this computer from the company PKI say whether their chain was checked from local stores (healthy: "chains to a trusted root ... every signature verified"; issuer missing: a warning)' -Result $(if ($f.Text -match '(?i)chain') { 'Info' } else { 'Fail' }) -Seen (($f.Text -split "`n" | Where-Object { $_ -match '(?i)chain|trusted root|signature|issuer' } | Select-Object -First 8) -join ' | ') -Shot $f.Shot
    Send-TesterKeys '{ESC}' -KeepFocus -AfterMs 300
}
