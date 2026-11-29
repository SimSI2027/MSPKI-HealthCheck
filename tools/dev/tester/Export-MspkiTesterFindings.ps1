<#
.SYNOPSIS
Developer-only (test round 0): flattens a results.json into findings-flat.csv for the accuracy review (one row per finding, with the
top-ranked cause). The output holds real names: write it only under out\ (never committed).
#>
param([Parameter(Mandatory = $true)][string]$Results, [Parameter(Mandatory = $true)][string]$OutCsv, [switch]$Show)
Add-Type -AssemblyName System.Web.Extensions
$ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
$ser.MaxJsonLength = [int]::MaxValue
$r = $ser.DeserializeObject([System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $Results).Path))
$i = 0
$rows = foreach ($f in $r['Findings']) {
    $i++
    $top = ''; $top2 = ''
    $dg = $f['Diagnosis']
    if ($dg -and $dg['Causes']) {
        $cs = @($dg['Causes'])
        $top = '{0} [{1}]' -f $cs[0]['Cause'], $cs[0]['Likelihood']
        if ($cs.Count -gt 1) { $top2 = '{0} [{1}]' -f $cs[1]['Cause'], $cs[1]['Likelihood'] }
    }
    [pscustomobject]@{ N = $i; Id = $f['Id']; Status = $f['Status']; Severity = $f['Severity']; Confidence = $f['Confidence']; StatusCode = $f['StatusCode']
        Category = $f['Category']; Target = [string]$f['Target']; RelatedCA = [string]$f['RelatedCA']; Message = [string]$f['Message']; TopCause = $top; SecondCause = $top2 }
}
$rows | Export-Csv -LiteralPath $OutCsv -NoTypeInformation -Encoding UTF8
if ($Show) {
    'Exit code {0}; {1}' -f $r['ExitCode'], (($rows | Group-Object Status | ForEach-Object { '{0}={1}' -f $_.Name, $_.Count }) -join ' ')
    foreach ($x in ($rows | Where-Object { $_.Status -ne 'Pass' })) {
        '{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}' -f $x.N, $x.Status, $x.Severity, $x.Confidence, $x.StatusCode, $x.Category, $x.Target.Substring(0, [Math]::Min(80, $x.Target.Length)), $x.Message.Substring(0, [Math]::Min(260, $x.Message.Length))
        if ($x.TopCause) { '      cause1: ' + $x.TopCause.Substring(0, [Math]::Min(160, $x.TopCause.Length)) }
    }
}
