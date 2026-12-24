# Found by a walk through the window with real keys and the accessibility tree: on the Run log page a screen reader read every line as raw data ("@{Text=...; Level=...}"),
# because the rows had no name of their own. Every list of the window whose rows are objects names its rows.
BeforeDiscovery {
    $x = New-Object Xml; $x.Load((Join-Path (Split-Path -Parent $PSScriptRoot) 'src\Gui\MainWindow.xaml'))
    $n = New-Object Xml.XmlNamespaceManager($x.NameTable); $n.AddNamespace('w', 'http://schemas.microsoft.com/winfx/2006/xaml/presentation'); $n.AddNamespace('x', 'http://schemas.microsoft.com/winfx/2006/xaml')
    # the list of the pages holds its items in the file itself, each with its own name
    $lists = @($x.SelectNodes('//w:ListBox[@x:Name]', $n) | Where-Object { -not $_.SelectSingleNode('w:ListBoxItem', $n) } | ForEach-Object {
            $set = @($_.SelectNodes('w:ListBox.ItemContainerStyle/w:Style/w:Setter[@Property="AutomationProperties.Name"]', $n))
            @{ List = [string]$_.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml'); Binding = $(if ($set.Count) { [string]$set[0].Value + @($set[0].SelectNodes('.//w:Binding/@Path', $n) | ForEach-Object { '{Binding ' + $_.Value + '}' }) } else { '' }) } })
}
Describe 'the rows of a list say what they are to a screen reader' {
    It 'the check sees the lists of the window' -TestCases @(@{ Count = @($lists).Count }) { param($Count) $Count | Should -BeGreaterThan 7 }
    It 'list <List>: its rows have a name of their own' -TestCases $lists { param($List, $Binding) $Binding | Should -Match '^\{Binding' }
}
Describe 'a line of the run log' {
    BeforeAll { . (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\Gui\GuiModel.ps1') }
    It 'is read as the line that is shown' {
        $row = New-MspkiGuiLogRow -Text '2026-01-01T10:00:00.000Z [INFO] Run started.'; [string]$row.Text | Should -Match 'Run started'; [string]$row.Text | Should -Not -Match '@\{'
    }
}