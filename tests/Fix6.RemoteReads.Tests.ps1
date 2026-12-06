# FIX-6 (AUDIT-6B A6B-29): every remote read session to a CA or NDES host requires Kerberos (no fallback to NTLM through Negotiate), and
# stays read-only. Static checks of the three readers.

BeforeAll { $script:Root = Split-Path $PSScriptRoot -Parent }

Describe 'A6B-29: remote read sessions require Kerberos' {
    It 'each New-CimSession of the CA-side, NDES and service exit-code readers says -Authentication Kerberos' {
        foreach ($f in 'src\Discovery\CAConfiguration.ps1', 'src\Discovery\NdesConfiguration.ps1', 'src\Discovery\CAServiceState.ps1') {
            $src = [System.IO.File]::ReadAllText((Join-Path $script:Root $f))
            $all = @([regex]::Matches($src, 'New-CimSession [^\r\n]*'))
            $all.Count | Should -BeGreaterThan 0 -Because $f
            foreach ($m in $all) { $m.Value | Should -Match '-Authentication Kerberos' -Because $f }
            $src | Should -Not -Match '-Credential|Set-CimInstance|Invoke-Command|New-PSSession' -Because $f
        }
    }
}