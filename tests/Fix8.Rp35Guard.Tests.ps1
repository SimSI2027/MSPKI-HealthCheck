# FIX-8 (live cycle L22): RP-35's ESC4 guard (added in FIX-8 for VERIFY-1 V1-09) refused a template that Authenticated Users may only read
# and enroll for. It tested the ACE's rights against .NET's composite values GenericAll and GenericWrite, which hold the read bits too, so
# every Allow ACE of a broad group matched. These tests run only the guard's own lines (the broad-group test and the $esc4 filter, data from
# the catalog) against access lists built in memory: nothing is read from or written to a directory. Example SIDs only.

BeforeAll {
    $script:Catalog = @(Get-ChildItem (Join-Path $PSScriptRoot '..\src\Knowledge') -Filter 'FixScripts.*.psd1' | ForEach-Object { @((Import-PowerShellDataFile $_.FullName).Entries) })
    $script:Lines = @(([string]($script:Catalog | Where-Object { $_.Id -eq 'RP-35' }).Script) -split "`r?`n")
    $from = -1; $to = -1
    for ($i = 0; $i -lt $script:Lines.Count; $i++) {
        if ($from -lt 0 -and $script:Lines[$i] -match '^\$broad = ') { $from = $i }
        if ($from -ge 0 -and $script:Lines[$i] -match '^if \(\$esc4\.Count -gt 0\)') { $to = $i - 1; break }
    }
    $script:Guard = $(if ($from -ge 0 -and $to -gt $from) { ($script:Lines[$from..$to] -join "`n") + "`n`$esc4" } else { '' })
    $script:Rule = {
        param([string]$Sid, [string]$Rights, [string]$ObjectType = '')
        $id = New-Object System.Security.Principal.SecurityIdentifier($Sid)
        $r = [System.DirectoryServices.ActiveDirectoryRights]$Rights
        if ($ObjectType) { New-Object System.DirectoryServices.ActiveDirectoryAccessRule($id, $r, 'Allow', [guid]$ObjectType) }
        else { New-Object System.DirectoryServices.ActiveDirectoryAccessRule($id, $r, 'Allow') }
    }
    # Runs the guard lines with $t standing for the template object; returns the SIDs the guard counts as ESC4.
    $script:Esc4 = {
        param([object[]]$Rules)
        $sec = New-Object System.DirectoryServices.ActiveDirectorySecurity
        foreach ($x in $Rules) { $sec.AddAccessRule($x) }
        $t = [pscustomobject]@{ ObjectSecurity = $sec }
        @(& ([scriptblock]::Create($script:Guard)))
    }
    $script:AU = 'S-1-5-11'
    $script:DomainUsers = 'S-1-5-21-1000000001-1000000002-1000000003-513'
    $script:DomainAdmins = 'S-1-5-21-1000000001-1000000002-1000000003-512'
    $script:EnrollGuid = '0e10c968-78fb-11d2-90d4-00c04f79dc55'
    $script:NameFlagGuid = 'ea1dddc4-60ff-416e-8cc0-17cee534bce7'
    $script:OtherAttrGuid = 'bf967a0d-0de6-11d0-a285-00aa003049e2'
}

Describe 'RP-35 ESC4 guard: only a real write right of a broad group counts' {
    It 'finds the guard lines in the catalog text' { $script:Guard | Should -Match '\$esc4 = ' }
    It 'does not count read, execute or the Enroll right of Authenticated Users (the lab template that was refused)' {
        $rules = @((& $script:Rule $script:AU 'GenericRead'), (& $script:Rule $script:AU 'ReadProperty, GenericExecute'),
            (& $script:Rule $script:AU 'ReadProperty, WriteProperty, ExtendedRight' $script:EnrollGuid))
        @(& $script:Esc4 $rules).Count | Should -Be 0
    }
    It 'counts full control, write-DACL and write-owner of a broad group' {
        @(& $script:Esc4 @(& $script:Rule $script:AU 'GenericAll')) | Should -Be @($script:AU)
        @(& $script:Esc4 @(& $script:Rule $script:DomainUsers 'WriteDacl')) | Should -Be @($script:DomainUsers)
        @(& $script:Esc4 @(& $script:Rule 'S-1-1-0' 'WriteOwner')) | Should -Be @('S-1-1-0')
    }
    It 'counts a write to all properties, and to an attribute that decides what a certificate may be used for' {
        @(& $script:Esc4 @(& $script:Rule $script:AU 'WriteProperty')) | Should -Be @($script:AU)
        @(& $script:Esc4 @(& $script:Rule $script:AU 'GenericWrite')) | Should -Be @($script:AU)
        @(& $script:Esc4 @(& $script:Rule $script:AU 'WriteProperty' $script:NameFlagGuid)) | Should -Be @($script:AU)
    }
    It 'does not count a write to an unrelated single attribute, nor full control of a group that is not broad' {
        @(& $script:Esc4 @(& $script:Rule $script:AU 'WriteProperty' $script:OtherAttrGuid)).Count | Should -Be 0
        @(& $script:Esc4 @(& $script:Rule $script:DomainAdmins 'GenericAll')).Count | Should -Be 0
    }
}
