# DAY-3 item 2 (ROADMAP N2-2): the CA-side, NDES and IIS readers compare WMI return values as unsigned 32-bit numbers (HRESULT-safe).
# StdRegProv answers a value of the wrong type with 0x80041005 (WBEM_E_TYPE_MISMATCH, 2147749893). As a UInt32 it overflowed the old
# [int] casts and turned the whole read into an error; given as a negative Int32 it must mean the same code. Red on the old readers.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Mismatch = [uint32]2147749893
    $script:MismatchSigned = [int](-2147217403)
    # Every registry value answers "wrong type" (or "not found" where the reader probes the CA key), so nothing can be read; the read
    # itself must still finish with an outcome, never an overflow error.
    $script:RunCa = {
        param($Code)
        $global:D3Code = $Code
        InModuleScope MspkiHealthCheck {
            Mock New-CimSessionOption { $null }
            Mock New-CimSession { [pscustomobject]@{ Name = 'fake' } }
            Mock Remove-CimSession { } -RemoveParameterType CimSession
            Mock Get-CimInstance -RemoveParameterType CimSession { @() }
            Mock Invoke-CimMethod -RemoveParameterType CimSession {
                if ($Arguments.sValueName -eq 'CommonName') { return [pscustomobject]@{ ReturnValue = 0; sValue = 'Example Issuing CA' } }
                return [pscustomobject]@{ ReturnValue = $global:D3Code }
            }
            & $script:MspkiCaConfigReader 'ca01.corp.example.test' 'Example Issuing CA' 5
        }
    }
}

AfterAll { Remove-Variable -Name D3Code -Scope Global -ErrorAction SilentlyContinue }

Describe 'CA-side reader: wrong-type return codes (N2-2)' {
    It 'reads on with a UInt32 0x80041005: outcome Read, nothing read, no overflow' {
        $o = & $script:RunCa $script:Mismatch
        $o.Outcome | Should -Be 'Read'
        [string]$o.Detail | Should -Not -Match 'too large|too small|Int32'
        $o.Values.AuditFilterRead | Should -BeFalse
        $o.Values.AuditFilterMissing | Should -BeFalse
        $o.Values.OsRead | Should -BeFalse
    }
    It 'reads on with the same code as a negative Int32' {
        $o = & $script:RunCa $script:MismatchSigned
        $o.Outcome | Should -Be 'Read'
        $o.Values.AuditFilterRead | Should -BeFalse
    }
    It 'still treats 0 as read and 1 as missing' {
        $o = & $script:RunCa 1
        $o.Outcome | Should -Be 'Read'
        $o.Values.AuditFilterMissing | Should -BeTrue
    }
}

Describe 'NDES template reader: wrong-type return codes (N2-2)' {
    It 'finishes with "no key", not an overflow error' {
        $global:D3Code = $script:Mismatch
        $o = InModuleScope MspkiHealthCheck {
            Mock New-CimSessionOption { $null }
            Mock New-CimSession { [pscustomobject]@{ Name = 'fake' } }
            Mock Remove-CimSession { } -RemoveParameterType CimSession
            Mock Invoke-CimMethod -RemoveParameterType CimSession { [pscustomobject]@{ ReturnValue = $global:D3Code } }
            & $script:MspkiNdesConfigReader 'ndes01.corp.example.test' 5
        }
        $o.Outcome | Should -Be 'NoKey'
    }
    It 'still reads access denied (5) as Denied, also as a UInt32' {
        $global:D3Code = [uint32]5
        $o = InModuleScope MspkiHealthCheck {
            Mock New-CimSessionOption { $null }
            Mock New-CimSession { [pscustomobject]@{ Name = 'fake' } }
            Mock Remove-CimSession { } -RemoveParameterType CimSession
            Mock Invoke-CimMethod -RemoveParameterType CimSession { [pscustomobject]@{ ReturnValue = $global:D3Code } }
            & $script:MspkiNdesConfigReader 'ndes01.corp.example.test' 5
        }
        $o.Outcome | Should -Be 'Denied'
    }
}

Describe 'No [int] cast of a WMI return value is left (static)' {
    It 'the three readers compare return values through their unsigned helper only' {
        foreach ($rel in @('src\Discovery\CAConfiguration.ps1', 'src\Discovery\NdesConfiguration.ps1', 'src\Discovery\WebServerState.ps1')) {
            $t = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $rel))
            $t | Should -Not -Match '\[int\]\s*\$\w+\.ReturnValue' -Because $rel
            $t | Should -Not -Match '\[int64\]\s*\$(?!o\.)\w+\.ReturnValue' -Because $rel  # only the helper's own $o
        }
    }
}
