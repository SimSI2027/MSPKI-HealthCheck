# FIX-3B, the parts of finding C3B-10 that are data, not layout (no window is opened here): the footer of the Timeline counts a lookalike as a
# lookalike, never as a certificate generation or a CA; and a card of the PKI services page says one reason once, not once for each CA.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src\Gui') -Filter 'Gui*.ps1' | Where-Object { $_.Name -in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiLifecycle.ps1') })) { . $f.FullName }
    $script:Dot = [string][char]0x00B7
    $script:Group = { param([string]$Key, [string]$Name, [string[]]$Certs, [string[]]$Crls = @()) [pscustomobject]@{ Key = $Key; Name = $Name; Certs = @($Certs | ForEach-Object { [pscustomobject]@{ Kind = $_ } }); Crls = @($Crls | ForEach-Object { [pscustomobject]@{ Kind = $_ } }) } }
    $script:Row = {
        param([string]$Id, [string]$Ca, [string]$Message, [string]$Status = 'Skipped', [string]$Code = 'UNSUPPORTED', [int]$Rank = 1)
        [pscustomobject]@{ Id = $Id; Category = 'NDES'; Status = $Status; StatusRank = $Rank; StatusPill = (Get-MspkiGuiStatusPill -Value $Status); Message = $Message
            Finding = [pscustomobject]@{ Id = $Id; Category = 'NDES'; Status = $Status; StatusCode = $Code; Target = $Ca; RelatedCA = $Ca; Message = $Message; EntityIds = @() } }
    }
    $script:NotRead = { param([string]$Ca) 'The CA database of {0} was not read for NDES evidence: the CA database reader (part of the AD CS management tools) is not installed on this computer.' -f $Ca }
    $script:Ndes = { param([object[]]$Rows) @(Get-MspkiGuiServiceSection -Index $null -Rows $Rows | Where-Object { $_.Kind -eq 'NDES' })[0] }
}

Describe 'C3B-10: the footer of the Timeline' {
    BeforeAll {
        $script:Groups = @((& $script:Group 'ca:one' 'Example-Root-CA' @('Cert', 'Cert') @('Crl')), (& $script:Group 'ca:two' 'Example-Sub-CA2' @('Cert', 'Missing') @('Crl', 'Missing')), (& $script:Group 'local:this-computer' 'This computer' @('Cert')))
    }
    It 'counts the certificate generations and the CAs as before' {
        Get-MspkiGuiTimelineStatsText -Groups $script:Groups -Mode 'Certificates' | Should -BeExactly ('4 certificate generations {0} 2 CAs' -f $script:Dot)
        Get-MspkiGuiTimelineStatsText -Groups $script:Groups -Mode 'Crls' | Should -BeExactly ('2 CRLs {0} 2 CAs' -f $script:Dot)
    }
    It 'counts a lookalike apart: not one more generation, not one more CA' {
        $g = @($script:Groups) + @((& $script:Group 'lookalike:example-sub-ca2' 'Lookalike of Example-Sub-CA2' @('Cert')))
        Get-MspkiGuiTimelineStatsText -Groups $g -Mode 'Certificates' | Should -BeExactly ('4 certificate generations {0} 2 CAs {0} 1 lookalike' -f $script:Dot)
        Get-MspkiGuiTimelineStatsText -Groups $g -Mode 'Crls' | Should -BeExactly ('2 CRLs {0} 2 CAs' -f $script:Dot)
    }
    It 'is the text the window shows' {
        $t = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\GuiTimelinePage.ps1'))
        $t | Should -Match 'TxtTlStats\.Text = Get-MspkiGuiTimelineStatsText '
    }
}

Describe 'C3B-10: a card of the PKI services page says one reason once' {
    It 'shows one line for the same "could not check" on five CAs, and names how many' {
        $rows = @(foreach ($i in 1..5) { & $script:Row ('F-{0}' -f $i) ('Example-CA{0}' -f $i) (& $script:NotRead ('Example-CA{0}' -f $i)) })
        $s = & $script:Ndes $rows
        @($s.Findings).Count | Should -Be 1
        $s.Findings[0].Message | Should -BeExactly 'The CA database of Example-CA1 (and 4 other CAs) was not read for NDES evidence: the CA database reader (part of the AD CS management tools) is not installed on this computer.'
        # It opens a real finding, and the count in the heading stays the count of findings.
        $s.Findings[0].Id | Should -Be 'F-1'
        $s.FindingCount | Should -Be 5
        $s.MoreText | Should -BeNullOrEmpty
        # The rows of the Findings page are not touched.
        $rows[0].Message | Should -BeExactly (& $script:NotRead 'Example-CA1')
    }
    It 'says "1 other CA" for two, and keeps different reasons apart' {
        $s = & $script:Ndes @((& $script:Row 'F-1' 'CA01' (& $script:NotRead 'CA01')), (& $script:Row 'F-2' 'CA02' (& $script:NotRead 'CA02')), (& $script:Row 'F-3' 'CA03' 'The CA database of CA03 was not read for NDES evidence because the CA did not answer earlier (see the CA findings).' 'Skipped' 'NOT_APPLICABLE'))
        @($s.Findings).Count | Should -Be 2
        $s.Findings[0].Message | Should -Match '^The CA database of CA01 \(and 1 other CA\) was not read'
        $s.Findings[1].Message | Should -Match '^The CA database of CA03 was not read'
    }
    It 'never folds a problem: every finding that is not "could not check" keeps its own line' {
        $rows = @(foreach ($i in 1..3) { & $script:Row ('F-{0}' -f $i) ('CA0{0}' -f $i) ('Something is wrong with CA0{0}.' -f $i) 'Warning' 'CONFIG_RISK' 5 })
        @((& $script:Ndes $rows).Findings).Count | Should -Be 3
    }
    It 'the room that is freed shows findings that were hidden; "and N more" counts only what is not on the card' {
        $rows = @(foreach ($i in 1..5) { & $script:Row ('F-{0}' -f $i) ('Example-CA{0}' -f $i) (& $script:NotRead ('Example-CA{0}' -f $i)) }) + @(foreach ($i in 6..11) { & $script:Row ('F-{0}' -f $i) 'x' ('Note number {0}.' -f $i) 'Information' 'OK' 0 })
        $s = & $script:Ndes $rows
        @($s.Findings).Count | Should -Be 5
        $s.FindingCount | Should -Be 11
        $s.MoreText | Should -BeExactly 'and 2 more on the Findings page'
    }
}