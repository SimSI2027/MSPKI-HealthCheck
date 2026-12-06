# FIX-6 D4 (AUDIT-6B ruling G1-3, A5-26): a finding may carry a rule name where it is made; the topic is chosen from the rule name first,
# and the text rules of Diagnosis.psd1 are only the fallback. Every rule name used in src\ maps to a topic, and every mapped name is used.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
}

Describe 'G1-3: rule names before wording' {
    It 'a finding with a rule name gets the rule''s topic whatever its wording says' {
        $r = InModuleScope MspkiHealthCheck {
            $f = New-MspkiFinding -Stage 'Analysis' -Category 'CA' -Target 'Example-Old-CA' -Status 'Skipped' -StatusCode 'NOT_TESTED' -Confidence 'Unknown' -Sources @('x') -Scope 'Local' `
                -Rule 'cert-publishers-not-checked' -Message 'Words that no text rule knows.'
            [pscustomobject]@{ Rule = $f.Rule; D = (Resolve-MspkiDiagnosisTopic -Finding $f) }
        }
        $r.Rule | Should -Be 'cert-publishers-not-checked'
        $r.D.Topic | Should -Be 'CERT_PUBLISHERS_NOT_CHECKED'
        $r.D.Match | Should -Be 'RuleName'
    }
    It 'a finding without a rule name (or from an older result) still uses the text rules' {
        $d = InModuleScope MspkiHealthCheck {
            $f = [pscustomobject]@{ Category = 'CA'; StatusCode = 'NOT_TESTED'; Message = 'The CA-side settings of Example-Sub-CA could not be read: no answer.'; Target = 'Example-Sub-CA'; Notes = '' }
            Resolve-MspkiDiagnosisTopic -Finding $f
        }
        $d.Topic | Should -Be 'CA_SETTINGS_NOT_READ'
        $d.Match | Should -Be 'Rule'
    }
    It 'every rule name used in src maps to a topic that exists, and every mapped name is used' {
        $kb = InModuleScope MspkiHealthCheck { Get-MspkiDiagnosisKnowledge -Reload }
        $used = @(Get-ChildItem (Join-Path $script:RepoRoot 'src') -Recurse -Filter *.ps1 | ForEach-Object { [regex]::Matches([IO.File]::ReadAllText($_.FullName), "-Rule '([a-z0-9-]+)'") | ForEach-Object { $_.Groups[1].Value } } | Sort-Object -Unique)
        $used.Count | Should -BeGreaterThan 0
        foreach ($u in $used) { $kb.RuleTopics.ContainsKey($u) | Should -BeTrue -Because $u; $kb.Topics.ContainsKey([string]$kb.RuleTopics[$u]) | Should -BeTrue -Because $u }
        foreach ($k in @($kb.RuleTopics.Keys)) { $used | Should -Contain $k }
    }
}