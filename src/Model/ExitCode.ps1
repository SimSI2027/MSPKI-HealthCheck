# Exit codes (REQUIREMENTS section 2):
#   0 passed or not applicable, 2 informational, 3 warnings, 4 failures or critical,
#   5 incomplete: a check this tool makes could not be completed for a reason other than permissions, or the run was interrupted,
#   6 incomplete because of permissions.
# Precedence: 4 > 6 > 5 > 3 > 2 > 0. Information findings with StatusCode OK are plain inventory facts
# and do not raise the exit code.
#
# Admin-only checks (owner decision D19, 2026-12-01): a check that only an administrator can complete (the CA-side settings read on a
# CA host; the CA database reads) is reported as "needs rights" (Skipped / PERMISSION_DENIED) in the findings, the coverage and the
# report, but it does not by itself make the run "permissions" (6) or "incomplete" (5). Those codes are for checks a normal domain user
# is expected to complete and could not. Get-MspkiExitCodeInfo says how many such checks were not counted.
#
# What makes a run incomplete (5), FIX-1 item 2.7 (PD-11): a finding that says a check could NOT BE COMPLETED:
#   - status Error (an unexpected error, which can be a fault of this tool);
#   - UNSUPPORTED: this computer cannot make the check (no signature APIs, COM class missing, not Windows PowerShell 5.1);
#   - CA_NO_ANSWER: a CA did not answer and the cause is not known;
#   - NOT_TESTED: something the tool looks for could not be asked at all (HTTPS of the host does not work).
# What does NOT make it incomplete: a finding with the status NotApplicable (whatever its code), and a check that was skipped by design
# or by the user's own switch (Skipped / NOT_APPLICABLE: -SkipNetwork, the Intune connector on another computer, the CA database
# reader that is not installed here). Nothing the tool can do was left undone in those cases.

$script:MspkiExitCodeTable = @{
    0 = @{ Name = 'Passed'; Meaning = 'Every check passed or was not applicable (checks that only an administrator can complete are listed as "needs rights" and do not change the code).' }
    2 = @{ Name = 'Informational'; Meaning = 'No warnings or failures, but some findings need a look (information that is not a plain inventory fact).' }
    3 = @{ Name = 'Warnings'; Meaning = 'At least one warning and no failures.' }
    4 = @{ Name = 'Failures'; Meaning = 'At least one failure or critical finding.' }
    5 = @{ Name = 'Incomplete (a check could not be completed)'; Meaning = 'A check this tool makes could not be completed (unsupported on this computer, an error, a CA that did not answer for an unknown reason, a service that could not be tested), or the run was interrupted, so the result is incomplete. Checks that are not applicable or skipped by design do not count.' }
    6 = @{ Name = 'Incomplete (permissions)'; Meaning = 'A check that a normal domain user is expected to complete was refused to the account running the tool, so the result is incomplete. Checks that only an administrator can complete do not count.' }
}

$script:MspkiIncompleteCodes = @('UNSUPPORTED', 'CA_NO_ANSWER', 'NOT_TESTED')

# Sources of the checks that only an administrator can complete (D19): the CA-side settings (registry of the CA host over WinRM) and
# the CA database (CertificateAuthority.View: Read on the CA is for CA administrators and certificate managers).
# BUILD-4 B4-09: 'Local:Win32_Service' too. Windows lets interactive and service sign-ins and administrators list the services
# (Service Control Manager security: enumerate for IU, SU, BA); a normal user's batch sign-in (a scheduled task) is refused. In an
# interactive session the read succeeds, so the refusal only appears where a normal user cannot complete it.
$script:MspkiAdminOnlySources = @('CAHost:WMI:StdRegProv', 'CA:CertificateAuthority.View', 'Local:Win32_Service', 'NdesHost:WMI:StdRegProv')

function Test-MspkiAdminOnlyFinding {
    <#
    .SYNOPSIS
    True for a "needs rights" finding of a check that only an administrator can complete (owner decision D19). Such a finding never
    decides the exit code.
    #>
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding) { return $false }
    if ([string]$Finding.StatusCode -ne 'PERMISSION_DENIED') { return $false }
    foreach ($s in @($Finding.Sources)) { if ($script:MspkiAdminOnlySources -contains [string]$s) { return $true } }
    return $false
}

function Test-MspkiAdminOnlyGapFinding {
    <#
    .SYNOPSIS
    FIX-6 (AUDIT-6B A6B-27; D19, D27): True for any finding of a check that only an administrator can complete that was not completed
    (needs rights, no answer, not tested, an error). No such finding changes the exit code; the exit-code note counts them.
    #>
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding) { return $false }
    # FIX-15 (D62): a check that was partly made and says so ("Partly checked") is not a check that could not be completed.
    if (Test-MspkiAdminPartlyCheckedFinding -Finding $Finding) { return $false }
    if ([string]$Finding.Status -notin @('Skipped', 'Error') -and [string]$Finding.StatusCode -notin @('PERMISSION_DENIED', 'NOT_TESTED', 'CA_NO_ANSWER', 'UNSUPPORTED')) { return $false }
    foreach ($s in @($Finding.Sources)) { if ($script:MspkiAdminOnlySources -contains [string]$s) { return $true } }
    return $false
}

# FIX-12 (owner decisions D41 and D42): results that keep their own status and never change the exit code (nor the GUI's score).
$script:MspkiWatchListSources = @('User:WatchAddress', 'TLS:Handshake')

function Test-MspkiWatchListFinding {
    <#
    .SYNOPSIS
    D41: True for a watch-list result, a finding whose only sources are the user's own list of addresses (and the TLS handshake made for
    it): the watch-list stage's findings and the notes about a listed address the NDES stage did not use. A PKI finding that a listed
    address helped confirm (the NDES host of D34) keeps its own sources and is not one.
    #>
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding) { return $false }
    $src = @(@($Finding.Sources) | Where-Object { $_ } | ForEach-Object { [string]$_ })
    if ($src -notcontains 'User:WatchAddress') { return $false }
    return (@($src | Where-Object { $script:MspkiWatchListSources -notcontains $_ }).Count -eq 0)
}

function Test-MspkiOcspCacheNoteFinding {
    <#
    .SYNOPSIS
    D42: True for the OCSP response-cache note (Information / STALE_DATA in OCSP: a Windows Online Responder answered from its cache).
    Information only. A stale answer that matters is a Warning or a Fail and is not this note.
    #>
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding) { return $false }
    return ([string]$Finding.Category -eq 'OCSP' -and [string]$Finding.Status -eq 'Information' -and [string]$Finding.StatusCode -eq 'STALE_DATA')
}

# PQC-1 (owner decision D49): "Not checked: this Windows can't verify <algorithm>" is a limit of the computer that runs the check, not of
# the PKI. It never changes the exit code and never makes the run incomplete by itself. Such findings carry this source.
$script:MspkiPlatformLimitSource = 'Local:SignatureAlgorithmSupport'

function Get-MspkiPlatformLimitNote {
    # The learning note shown with a platform-limit finding (D49).
    [CmdletBinding()]
    param()
    return 'Learning note: this computer''s Windows has no verifier for this signature algorithm, so neither this product nor Windows could check the signature here. That is a limit of this computer, not a fault of the PKI, and it does not change the exit code. Post-quantum algorithms (ML-DSA) need a Windows release or update that implements them (for clients, Windows 11 24H2 or later with the November 2025 update; see the Quantum Readiness section). Run the check on such a computer to verify these signatures.'
}

function Test-MspkiPlatformLimitFinding {
    # D49: True for a finding whose only gap is that this Windows cannot verify a signature algorithm.
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding) { return $false }
    return (@($Finding.Sources | Where-Object { [string]$_ -eq $script:MspkiPlatformLimitSource }).Count -gt 0)
}

function Test-MspkiQuantumReadinessFinding {
    # PQC-1 (design section 2): a Quantum Readiness finding (PQ-01 to PQ-12) never changes the PKI score or the exit code.
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding) { return $false }
    return (@($Finding.Sources | Where-Object { [string]$_ -eq 'Analysis:QuantumReadiness' }).Count -gt 0)
}

function Test-MspkiAdminPartlyCheckedFinding {
    # FIX-15 (owner decision D62): an administrator-only check that was made in part and says so ("Partly checked: ...", Information,
    # NOT_TESTED, from an administrator-only source): CA auditing with a complete audit filter whose Windows audit policy was not read.
    # Like every administrator-only result that is not a fault, it never changes the exit code (D19, D27).
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding -or [string]$Finding.Status -ne 'Information' -or [string]$Finding.StatusCode -ne 'NOT_TESTED') { return $false }
    if (-not ([string]$Finding.Message).StartsWith('Partly checked: ')) { return $false }
    foreach ($s in @($Finding.Sources)) { if ($script:MspkiAdminOnlySources -contains [string]$s) { return $true } }
    return $false
}

function Test-MspkiExitNeutralFinding {
    # D41, D42: a finding that never changes the exit code (a watch-list result, the OCSP response-cache note). PQC-1: also a platform
    # limit (D49) and every Quantum Readiness finding (design section 2). FIX-15: an administrator-only "Partly checked" result (D62).
    [CmdletBinding()]
    param($Finding)
    return ((Test-MspkiWatchListFinding -Finding $Finding) -or (Test-MspkiOcspCacheNoteFinding -Finding $Finding) -or
        (Test-MspkiPlatformLimitFinding -Finding $Finding) -or (Test-MspkiQuantumReadinessFinding -Finding $Finding) -or
        (Test-MspkiAdminPartlyCheckedFinding -Finding $Finding))
}

function Test-MspkiUserRefusedFinding {
    <#
    .SYNOPSIS
    True for a refusal of a check that a normal domain user is expected to complete (exit code 6).
    #>
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding) { return $false }
    return ([string]$Finding.StatusCode -eq 'PERMISSION_DENIED' -and -not (Test-MspkiAdminOnlyFinding -Finding $Finding))
}

function Test-MspkiReaderMissingFinding {
    <#
    .SYNOPSIS
    True for "the CA database reader is not installed on this computer" (UNSUPPORTED from the CA database read). REQUIREMENTS section 2:
    the missing reader does not make a run incomplete; D19: CA database reads never decide 5 or 6 by themselves (BUILD-3 C3-06).
    #>
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding) { return $false }
    if ([string]$Finding.StatusCode -ne 'UNSUPPORTED') { return $false }
    return (@($Finding.Sources | Where-Object { [string]$_ -eq 'CA:CertificateAuthority.View' }).Count -gt 0)
}

function Test-MspkiIncompleteFinding {
    <#
    .SYNOPSIS
    True for a finding that says a check this tool makes could not be completed (exit code 5). A finding with the status NotApplicable
    never is; a check skipped by design or by the user's switch (NOT_APPLICABLE) never is.
    #>
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding) { return $false }
    $st = [string]$Finding.Status
    if ($st -eq 'NotApplicable') { return $false }
    # FIX-6 (A6B-27): an administrator-only check that was not completed never makes the run incomplete (D19, D27).
    if (Test-MspkiAdminOnlyGapFinding -Finding $Finding) { return $false }
    if ($st -eq 'Error') { return $true }
    if (Test-MspkiReaderMissingFinding -Finding $Finding) { return $false }
    return ($script:MspkiIncompleteCodes -contains [string]$Finding.StatusCode)
}

function Get-MspkiExitCode {
    <#
    .SYNOPSIS
    Computes the process exit code from a set of findings.

    .PARAMETER Incomplete
    The run did not finish (for example Ctrl+C). The result is at least 5, unless a failure (4) or a
    permission problem (6) already decides the code.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), [switch]$Incomplete)
    # D41, D42 (FIX-12): watch-list results and the OCSP response-cache note keep their own status and are not counted.
    $all = @($Findings | Where-Object { $null -ne $_ -and -not (Test-MspkiExitNeutralFinding -Finding $_) })
    if (@($all | Where-Object { $_.Status -eq 'Fail' -or $_.Status -eq 'Critical' }).Count -gt 0) { return 4 }
    if (@($all | Where-Object { Test-MspkiUserRefusedFinding -Finding $_ }).Count -gt 0) { return 6 }
    if ($Incomplete) { return 5 }
    if (@($all | Where-Object { Test-MspkiIncompleteFinding -Finding $_ }).Count -gt 0) { return 5 }
    if (@($all | Where-Object { $_.Status -eq 'Warning' }).Count -gt 0) { return 3 }
    if (@($all | Where-Object { $_.Status -eq 'Information' -and $_.StatusCode -ne 'OK' }).Count -gt 0) { return 2 }
    return 0
}

function Get-MspkiExitCodeInfo {
    <#
    .SYNOPSIS
    Explains an exit code: name, meaning and the findings that decide it.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][int]$Code, [AllowEmptyCollection()][object[]]$Findings = @(), [bool]$Completed = $true)
    $every = @($Findings | Where-Object { $null -ne $_ })
    $all = @($every | Where-Object { -not (Test-MspkiExitNeutralFinding -Finding $_) })
    $t = $script:MspkiExitCodeTable[$Code]
    if ($null -eq $t) { $t = @{ Name = 'Unknown'; Meaning = 'Not a defined exit code.' } }
    $drivers = @()
    switch ($Code) {
        4 { $drivers = @($all | Where-Object { $_.Status -eq 'Fail' -or $_.Status -eq 'Critical' }) }
        6 { $drivers = @($all | Where-Object { Test-MspkiUserRefusedFinding -Finding $_ }) }
        5 { $drivers = @($all | Where-Object { Test-MspkiIncompleteFinding -Finding $_ }) }
        3 { $drivers = @($all | Where-Object { $_.Status -eq 'Warning' }) }
        2 { $drivers = @($all | Where-Object { $_.Status -eq 'Information' -and $_.StatusCode -ne 'OK' }) }
    }
    $notes = New-Object System.Collections.Generic.List[string]
    if (-not $Completed) { $notes.Add('The run did not finish; the exit code is at least 5.') }
    $adminOnly = @($all | Where-Object { Test-MspkiAdminOnlyFinding -Finding $_ }).Count
    if ($adminOnly -eq 1) { $notes.Add('1 check that only an administrator can complete was not made with this account ("needs rights"); it does not change the exit code.') }
    elseif ($adminOnly -gt 1) { $notes.Add(('{0} checks that only an administrator can complete were not made with this account ("needs rights"); they do not change the exit code.' -f $adminOnly)) }
    # FIX-6 (A6B-27): the same checks when they got no answer (for example remote management closed): not counted either, and said.
    $adminGap = @($all | Where-Object { (Test-MspkiAdminOnlyGapFinding -Finding $_) -and -not (Test-MspkiAdminOnlyFinding -Finding $_) }).Count
    if ($adminGap -eq 1) { $notes.Add('1 check that only an administrator can complete could not be completed (no answer, or an error); it does not change the exit code.') }
    elseif ($adminGap -gt 1) { $notes.Add(('{0} checks that only an administrator can complete could not be completed (no answer, or an error); they do not change the exit code.' -f $adminGap)) }
    $readerMissing = @($all | Where-Object { Test-MspkiReaderMissingFinding -Finding $_ }).Count
    if ($readerMissing -gt 0) { $notes.Add(('The issued-certificate inventory was not read for {0} CA(s): the CA database reader is not installed on this computer; this does not change the exit code.' -f $readerMissing)) }
    # D41, D42 (FIX-12): what was not counted, said in one line each.
    $watch = @($every | Where-Object { Test-MspkiWatchListFinding -Finding $_ }).Count
    if ($watch -eq 1) { $notes.Add('1 watch-list result keeps its own status and does not change the exit code.') }
    elseif ($watch -gt 1) { $notes.Add(('{0} watch-list results keep their own status and do not change the exit code.' -f $watch)) }
    if (@($every | Where-Object { Test-MspkiOcspCacheNoteFinding -Finding $_ }).Count -gt 0) { $notes.Add('The OCSP response-cache note is information only and does not change the exit code.') }
    # PQC-1 (D49, design section 2).
    $plat = @($every | Where-Object { Test-MspkiPlatformLimitFinding -Finding $_ }).Count
    if ($plat -eq 1) { $notes.Add('1 signature was not checked because this Windows cannot verify its algorithm; a limit of this computer, it does not change the exit code.') }
    elseif ($plat -gt 1) { $notes.Add(('{0} signatures were not checked because this Windows cannot verify their algorithm; a limit of this computer, they do not change the exit code.' -f $plat)) }
    if (@($every | Where-Object { Test-MspkiQuantumReadinessFinding -Finding $_ }).Count -gt 0) { $notes.Add('Quantum Readiness findings are information for planning and never change the exit code.') }
    $note = ($notes -join ' ')
    return [pscustomobject][ordered]@{
        Code = $Code; Name = $t.Name; Meaning = $t.Meaning; Note = $note
        DriverCount = $drivers.Count; DriverIds = [string[]]@($drivers | Select-Object -First 25 | ForEach-Object { $_.Id })
    }
}
