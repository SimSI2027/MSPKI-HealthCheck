# FIX-3B, finding C3B-07 (owner decision D63): DSA is "weak today" at every size, so every place that explains the classes says so: the key of
# the Quantum Readiness page and report, the title of finding PQ-03, its message and the documents. None calls DSA acceptable today.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:K = Import-PowerShellDataFile -Path (Join-Path $script:RepoRoot 'src\Knowledge\QuantumReadiness.psd1')
    $script:Class = { param([string]$Id) [string]@($script:K.Classes | Where-Object { $_.Id -eq $Id })[0].Meaning }
    $script:Card = $(if ($script:K.ContainsKey('PlanCards')) { $script:K.PlanCards['PQ-03'] } else { foreach ($v in $script:K.Values) { if ($v -is [hashtable] -and $v.ContainsKey('PQ-03')) { $v['PQ-03'] } } })
}

Describe 'C3B-07: the class of DSA in words' {
    It 'the engine classes a DSA key and signature as weak today' {
        $a = Import-PowerShellDataFile -Path (Join-Path $script:RepoRoot 'src\Knowledge\CryptoAlgorithms.psd1')
        $dsa = @($a.Algorithms | Where-Object { $_.Family -eq 'DSA' })
        $dsa.Count | Should -BeGreaterThan 0
        @($dsa | Where-Object { -not $_.WeakToday }).Count | Should -Be 0
    }
    It 'the key: "Weak today" names DSA, "Quantum-vulnerable" does not call it acceptable today' {
        (& $script:Class 'WeakToday') | Should -MatchExactly '(?<![A-Z])DSA\b'
        (& $script:Class 'QuantumVulnerable') | Should -Not -MatchExactly '(?<![A-Za-z])DSA\b'
        (& $script:Class 'QuantumVulnerable') | Should -MatchExactly 'RSA, ECDSA or EdDSA'
    }
    It 'PQ-03: the title and the reason name DSA' {
        [string]$script:Card.Title | Should -MatchExactly '(?<![A-Za-z])DSA\b'
        [string]$script:Card.Why | Should -MatchExactly '(?<![A-Za-z])DSA\b.*FIPS 186-5'
    }
    It 'the words of the key, the title and the finding name the same four things' {
        $msg = InModuleScope MspkiHealthCheck { $script:MspkiQrWeakTodayText }
        foreach ($t in (& $script:Class 'WeakToday'), [string]$script:Card.Title, $msg) {
            foreach ($w in 'SHA-1 or MD5', 'RSA under 2048 bits', 'under 256 bits', '(?<![A-Za-z])DSA\b') { $t | Should -MatchExactly $w }
        }
    }
    It 'the documents put DSA in the same class' {
        foreach ($f in 'docs\USER-GUIDE.md', 'docs\HOWTO\quantum-readiness.md') {
            $t = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $f))
            $t | Should -MatchExactly '(?m)^\| Weak today \|[^\r\n]*(?<![A-Za-z])DSA\b' -Because $f
            $t | Should -Not -MatchExactly '(?m)^\| Quantum-vulnerable \|[^\r\n]*(?<![A-Za-z])DSA\b' -Because $f
        }
    }
}