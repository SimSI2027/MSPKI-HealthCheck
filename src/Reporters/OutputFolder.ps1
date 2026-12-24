# The only place in the tool that writes to disk. Every write goes through Write-MspkiOutputFile,
# which refuses any path outside the current run output folder (hard rule 1: read-only).

$script:MspkiOutputFolder = ''

function New-MspkiOutputFolder {
    <#
    .SYNOPSIS
    Creates <Root>\<yyyyMMdd-HHmmss> (with a numeric suffix if it already exists) and makes it the
    only folder the tool may write to.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [DateTime]$Now = (Get-MspkiUtcNow).ToLocalTime()
    )
    try {
        $rootFull = [System.IO.Path]::GetFullPath($Root)
        $name = $Now.ToString('yyyyMMdd-HHmmss')
        $path = [System.IO.Path]::Combine($rootFull, $name)
        $i = 1
        while ([System.IO.Directory]::Exists($path) -or [System.IO.File]::Exists($path)) {
            $i++
            $path = [System.IO.Path]::Combine($rootFull, ('{0}-{1}' -f $name, $i))
        }
        [void][System.IO.Directory]::CreateDirectory($path)
    }
    catch { throw (Get-MspkiOutputFolderProblem -Root $Root -Exception $_.Exception) }
    $script:MspkiOutputFolder = $path
    return $path
}

function Get-MspkiOutputFolderProblem {
    <#
    .SYNOPSIS
    One plain sentence about an output folder that cannot be used: what is wrong with it, that nothing was checked, and what to do.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Root, [Parameter(Mandatory = $true)][System.Exception]$Exception)
    $e = $Exception
    while ($null -ne $e.InnerException -and $e -is [System.Management.Automation.RuntimeException]) { $e = $e.InnerException }
    $full = $Root; $drive = ''
    try { $full = [System.IO.Path]::GetFullPath($Root); $drive = [System.IO.Path]::GetPathRoot($full) } catch { $drive = '' }
    $why = $(
        # A folder path of 248 characters or more: .NET says "too long" or, as here, "could not find a part of the path".
        if ($e -is [System.IO.PathTooLongException] -or ($e -is [System.IO.DirectoryNotFoundException] -and $full.Length -ge 230)) { 'its path is too long for Windows ({0} characters)' -f $full.Length }
        elseif ([System.IO.File]::Exists($full)) { 'it is a file, not a folder' }
        elseif ($drive -and -not [System.IO.Directory]::Exists($drive)) { 'the drive or share {0} cannot be reached' -f $drive }
        elseif ($e -is [System.UnauthorizedAccessException]) { 'this account may not create anything there' }
        else { ([string]$e.Message).TrimEnd('.') }
    )
    return ('The output folder {0} cannot be used: {1}. Nothing was checked and nothing was written. Choose another output folder and start again.' -f $full, $why)
}

function Use-MspkiOutputFolder {
    <#
    .SYNOPSIS
    Creates the folder (if needed) and makes it the only folder the tool may write to. Used for report
    regeneration and the demo; a normal run uses New-MspkiOutputFolder.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    $full = [System.IO.Path]::GetFullPath($Path)
    [void][System.IO.Directory]::CreateDirectory($full)
    $script:MspkiOutputFolder = $full
    return $full
}

function Set-MspkiOutputFolder {
    <#
    .SYNOPSIS
    Sets the folder writes are allowed in (used by tests). The folder must already exist.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    $full = [System.IO.Path]::GetFullPath($Path)
    if (-not [System.IO.Directory]::Exists($full)) { throw ('Output folder does not exist: {0}' -f $full) }
    $script:MspkiOutputFolder = $full
}

function Get-MspkiOutputFolder {
    [CmdletBinding()]
    param()
    return $script:MspkiOutputFolder
}

function Assert-MspkiOutputPath {
    <#
    .SYNOPSIS
    Throws unless Path is a file inside the current run output folder.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not $script:MspkiOutputFolder) { throw 'No output folder is set; refusing to write.' }
    $full = [System.IO.Path]::GetFullPath($Path)
    $root = $script:MspkiOutputFolder.TrimEnd('\') + '\'
    if (-not $full.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw ('Refusing to write outside the run output folder: {0}' -f $full)
    }
    return $full
}

function Get-MspkiCertificateFileName {
    <#
    .SYNOPSIS
    The name of the .cer file of one CA certificate. In a deep folder the CA's name is cut so that the whole path stays within the 259
    characters that Windows allows by default; the first eight characters of the thumbprint keep the files apart.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Folder, [Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][string]$Thumbprint)
    $tail = '-{0}.cer' -f $Thumbprint.Substring(0, [Math]::Min(8, $Thumbprint.Length))
    $room = 259 - [System.IO.Path]::Combine($Folder, 'ca-certificate-' + $tail).Length
    if ($room -lt 1) { throw ('the path of the output folder is too long ({0} characters)' -f $Folder.Length) }
    return ('ca-certificate-' + $Name.Substring(0, [Math]::Min($Name.Length, $room)) + $tail)
}

function Write-MspkiOutputCertificate {
    <#
    .SYNOPSIS
    FIX-5 C1 (parity PW-1): writes the PUBLIC part of a CA certificate (its DER bytes, RawData) as a .cer file inside the run output folder,
    so that a later screen can show it in the Windows certificate dialog. Only certificate-shaped data is accepted; nothing else is written.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)]$Certificate)   # a certificate object read by the run (built only in src/Model/Certificate.ps1)
    if ($Certificate -isnot [System.Security.Cryptography.X509Certificates.X509Certificate2]) { throw 'The certificate must be a certificate object.' }
    $full = Assert-MspkiOutputPath -Path $Path
    if ([System.IO.Path]::GetExtension($full) -ne '.cer') { throw 'Only .cer files are written for certificates.' }
    $bytes = [byte[]]$Certificate.RawData
    if ($bytes.Length -lt 2 -or $bytes[0] -ne 0x30) { throw 'Not a DER certificate.' }
    [System.IO.File]::WriteAllBytes($full, $bytes)
}

function Write-MspkiOutputFile {
    <#
    .SYNOPSIS
    Writes (or appends) UTF-8 text to a file inside the run output folder. No BOM, unless -Bom is given
    (the CSV uses it so that Excel reads UTF-8 correctly).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Content,
        [switch]$Append,
        [switch]$Bom
    )
    $full = Assert-MspkiOutputPath -Path $Path
    $enc = New-Object System.Text.UTF8Encoding([bool]$Bom)
    if ($Append) { [System.IO.File]::AppendAllText($full, $Content, $enc) }
    else { [System.IO.File]::WriteAllText($full, $Content, $enc) }
    return
}
