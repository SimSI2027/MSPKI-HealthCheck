# The exact right that unlocks a check, in the words every "needs rights" / "could not check" message uses (owner decisions D64 and
# DAY-3 N2-1: the message names the right AND the host or CA, for example "local Administrators on <host>", "CA Administrator on <CA>").
# Text only: nothing here reads, asks or changes anything.

function Get-MspkiRightPhrase {
    <#
    .SYNOPSIS
    The exact right that unlocks a read, with the host or CA it applies to.
    .DESCRIPTION
    Kinds:
      LocalAdmin    "local Administrators on <host>" (WinRM and the in-box WMI classes on that host: CA-side settings, service state,
                    platform, IIS, NDES configuration).
      CaRead        "the Read permission on the CA <CA>" (the CA database: issued certificates, NDES requests).
      CaAdmin       "CA Administrator on <CA>".
      AdRead        "the Read permission on <object> in Active Directory, through the domain controller <host>" (FIX-4C, C4B-08: a
                    directory object every domain user may read by default; -Role names the domain controller).
    With no name the phrase names the role of the host or CA ("the CA host", "this CA") so it is never empty; callers pass the name
    whenever the run knows it.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][ValidateSet('LocalAdmin', 'CaRead', 'CaAdmin', 'AdRead')][string]$Kind,
        [string]$Name,
        [string]$Role = 'the host'
    )
    $n = [string]$Name
    switch ($Kind) {
        'LocalAdmin' { return ('local Administrators on {0}' -f $(if ($n) { $n } else { $Role })) }
        'CaRead' { if ($n) { return ('the Read permission on the CA {0}' -f $n) } else { return 'the Read permission on this CA' } }
        'CaAdmin' { return ('CA Administrator on {0}' -f $(if ($n) { $n } else { 'this CA' })) }
        'AdRead' { return ('the Read permission on {0} in Active Directory, through the domain controller {1}' -f $(if ($n) { $n } else { 'the object' }), $(if ($Role -and $Role -ne 'the host') { $Role } else { 'this run used' })) }
    }
}
