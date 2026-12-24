# The language settings of the user must not change what the product finds. PowerShell compares text without regard to case in the language of the
# running thread: under Turkish settings "Issuing" does not match '[a-z]+' (its capital I has another lower-case letter), so a CA with an "i" in
# its name lost its certificates and ten findings were missing (measured on a simulated estate). Calendars differ as well: under Thai or Arabic
# settings the year of a date is another number. The engine and the window therefore work in the invariant culture. All texts of the product are
# English, dates are written as yyyy-MM-dd, and nothing on the computer is changed: the setting belongs to one thread of this process.

function Set-MspkiFixedCulture {
    <#
    .SYNOPSIS
    Puts the current thread into the invariant culture and returns what it had before (for Restore-MspkiCulture). A runspace that this thread
    creates afterwards starts with the same culture.
    #>
    [CmdletBinding()]
    param()
    $t = [System.Threading.Thread]::CurrentThread
    $before = [pscustomobject]@{ Culture = $t.CurrentCulture; UICulture = $t.CurrentUICulture }
    $t.CurrentCulture = [System.Globalization.CultureInfo]::InvariantCulture
    $t.CurrentUICulture = [System.Globalization.CultureInfo]::InvariantCulture
    return $before
}

function Restore-MspkiCulture {
    <#
    .SYNOPSIS
    Gives the current thread the culture that Set-MspkiFixedCulture returned.
    #>
    [CmdletBinding()]
    param($Before)
    if ($null -eq $Before) { return }
    $t = [System.Threading.Thread]::CurrentThread
    $t.CurrentCulture = $Before.Culture
    $t.CurrentUICulture = $Before.UICulture
}