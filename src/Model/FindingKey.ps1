# Deterministic finding keys (GX8): the same check of the same thing gets the same Key in every run, so two runs can be compared.
# The Id (F0001...) is only the order within one run; the Key is what stays.

# Key rules version written to results.json (FindingKeyVersion). 1 (or absent): builds before FIX-5. 2 (FIX-5 B4): a CRL finding is keyed
# by its CA's name (older builds: the CA's full subject); a finding that stands for several identical ones carries MergedKeys.
$script:MspkiFindingKeyVersion = 2

function Update-MspkiLegacyFindingKey {
    <#
    .SYNOPSIS
    For a results file written with key rules 1: gives its CRL findings whose target is a full subject the Key this build gives the same
    finding (the target itself is kept as written), so History and compare pair them with newer runs. Returns how many keys changed.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $all = @($Findings | Where-Object { $null -ne $_ })
    $old = @($all | Where-Object { [string]$_.Category -eq 'CRL' -and [string]$_.Target -match '^\s*CN=' -and $null -ne $_.PSObject.Properties['Key'] -and $_.Key })
    if ($old.Count -eq 0) { return 0 }
    foreach ($f in $old) { $f | Add-Member -NotePropertyName 'LegacyKey' -NotePropertyValue ([string]$f.Key) -Force; $f.Key = '' }
    [void](Set-MspkiFindingKey -Findings $all)
    return $old.Count
}

function Get-MspkiFindingIdentity {
    <#
    .SYNOPSIS
    The text a finding's Key is made from: key version, category, status code, rule (the knowledge topic of a finding that is not passing),
    target and endpoint. Target and endpoint are trimmed and lower-cased so a name written in another case is the same thing.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, $Knowledge = $null)
    $rule = ''
    if ($null -ne $Finding.PSObject.Properties['Diagnosis'] -and $null -ne $Finding.Diagnosis -and $null -ne $Finding.Diagnosis.PSObject.Properties['Topic']) { $rule = [string]$Finding.Diagnosis.Topic }
    elseif (Test-MspkiFindingNeedsDiagnosis -Finding $Finding) {
        # Results written before the Key existed carry no Diagnosis everywhere: the rule is resolved the same way the run resolves it.
        try { $r = Resolve-MspkiDiagnosisTopic -Finding $Finding -Knowledge $Knowledge; if ($null -ne $r) { $rule = [string]$r.Topic } } catch { $rule = '' }
    }
    $norm = { param($v) (([string]$v).Trim() -replace '\s+', ' ').ToLowerInvariant() }
    $endpoint = ''
    if ($null -ne $Finding.PSObject.Properties['Endpoint']) { $endpoint = & $norm $Finding.Endpoint }
    $target = [string]$Finding.Target
    # B2-05 (FIX-5 B4, key version 2): a CRL finding names its CA by the CA's name; builds before it wrote the CA's full subject. Both
    # give the same identity, so the same CRL check keeps its Key across the change.
    if ([string]$Finding.Category -eq 'CRL') { $m = [regex]::Match($target, '^\s*CN=([^,]+)'); if ($m.Success) { $target = $m.Groups[1].Value } }
    return ('k1|{0}|{1}|{2}|{3}|{4}' -f [string]$Finding.Category, [string]$Finding.StatusCode, $rule, (& $norm $target), $endpoint)
}

function Get-MspkiFindingIdentityHash {
    # The Key text for an identity: "k1-" and 20 hex characters of its SHA-256.
    param([Parameter(Mandatory = $true)][string]$Identity, [Parameter(Mandatory = $true)]$Sha)
    $bytes = $Sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Identity))
    return ('k1-' + (-join ($bytes[0..9] | ForEach-Object { $_.ToString('x2') })))
}

function Set-MspkiFindingKey {
    <#
    .SYNOPSIS
    Gives every finding a deterministic Key ("k1-" and 20 hex characters of the SHA-256 of its identity). Two findings with the same identity
    in one run are told apart by their order (the second gets "#2" in its identity), which is the order the run produced them in.
    Returns how many keys were set. A finding that already has a Key keeps it.

    .DESCRIPTION
    Category, status code, rule and target name the check and its subject; the status is NOT part of the Key, so the same check that went
    from a warning to a failure keeps its Key and shows as changed when two runs are compared.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), $Knowledge = $null)
    if ($null -eq $Knowledge) { try { $Knowledge = Get-MspkiDiagnosisKnowledge } catch { $Knowledge = $null } }
    $seen = @{}
    $n = 0
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        foreach ($f in @($Findings)) {
            if ($null -eq $f) { continue }
            $id = ''
            try { $id = Get-MspkiFindingIdentity -Finding $f -Knowledge $Knowledge } catch { $id = 'k1|' + [string]$f.Category + '|' + [string]$f.StatusCode + '||' + ([string]$f.Target).ToLowerInvariant() + '|' }
            if ($seen.ContainsKey($id)) { $seen[$id]++; $id = '{0}#{1}' -f $id, $seen[$id] } else { $seen[$id] = 1 }
            if ($null -ne $f.PSObject.Properties['Key'] -and $f.Key) { continue }
            $f | Add-Member -NotePropertyName 'Key' -NotePropertyValue (Get-MspkiFindingIdentityHash -Identity $id -Sha $sha) -Force
            # B2-07 (FIX-5 B4): a finding that stands for several identical ones (Merge-MspkiSameHostFailure) also carries the keys those
            # would have had, so History pairs them with the separate findings of runs made before the merge.
            if ($null -ne $f.PSObject.Properties['MergedFrom'] -and @($f.MergedFrom).Count -gt 0) {
                $mk = New-Object System.Collections.Generic.List[string]
                foreach ($m in @($f.MergedFrom)) {
                    $stand = [pscustomobject]@{ Category = [string]$m.Category; StatusCode = [string]$f.StatusCode; Target = [string]$f.Target; Endpoint = [string]$m.Endpoint
                        Diagnosis = $(if ($null -ne $f.PSObject.Properties['Diagnosis']) { $f.Diagnosis } else { $null }) }
                    $mid = Get-MspkiFindingIdentity -Finding $stand -Knowledge $Knowledge
                    $mk.Add((Get-MspkiFindingIdentityHash -Identity $mid -Sha $sha))
                }
                $f | Add-Member -NotePropertyName 'MergedKeys' -NotePropertyValue ([string[]]$mk.ToArray()) -Force
            }
            $n++
        }
    }
    finally { $sha.Dispose() }
    return $n
}
