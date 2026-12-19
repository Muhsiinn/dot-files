# Dark themed Power Menu — mirrors hypr/scripts/power-menu.sh (Super+M)
Add-Type -AssemblyName PresentationFramework

$themePath = Join-Path $env:USERPROFILE ".config\anya-rice\theme.json"
$theme = if (Test-Path $themePath) {
    Get-Content $themePath -Raw | ConvertFrom-Json
} else {
    [pscustomobject]@{
        background = "#030906"; surface = "#09160e"; foreground = "#f2f4f2"
        accent = "#36d878"; accentLight = "#9cffbd"; accentDark = "#176b3a"
    }
}

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Title="Anya Power Menu" Width="300" SizeToContent="Height"
        WindowStartupLocation="CenterScreen" WindowStyle="None" AllowsTransparency="True"
        Background="Transparent" Topmost="True" ShowInTaskbar="False">
    <Border Background="$($theme.background)" BorderBrush="$($theme.accent)" BorderThickness="2" CornerRadius="8" Padding="14">
        <StackPanel>
            <TextBlock Text="Power  ·  Esc to cancel" Foreground="$($theme.accentLight)"
                       FontFamily="JetBrainsMono Nerd Font" FontSize="12" FontWeight="Bold" Margin="0,0,0,10"/>
            <StackPanel Name="Buttons"/>
        </StackPanel>
    </Border>
</Window>
"@

$window = [Windows.Markup.XamlReader]::Parse($xaml)
$panel = $window.FindName("Buttons")
$script:action = $null

$items = @("Lock", "Log out", "Suspend", "Reboot", "Shut down")
foreach ($label in $items) {
    $btn = New-Object System.Windows.Controls.Button
    $btn.Content = $label
    $btn.FontFamily = "JetBrainsMono Nerd Font"
    $btn.FontSize = 13
    $btn.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($theme.foreground)
    $btn.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($theme.surface)
    $btn.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($theme.accentDark)
    $btn.BorderThickness = New-Object System.Windows.Thickness(1)
    $btn.Padding = New-Object System.Windows.Thickness(10, 7, 10, 7)
    $btn.Margin = New-Object System.Windows.Thickness(0, 0, 0, 6)
    $btn.HorizontalContentAlignment = "Left"
    $btn.Cursor = "Hand"
    $captured = $label
    $btn.Add_Click({
        $script:action = $captured
        $window.Close()
    }.GetNewClosure())
    $panel.Children.Add($btn) | Out-Null
}

$window.Add_KeyDown({
    if ($_.Key -eq "Escape") { $window.Close() }
})

$window.ShowDialog() | Out-Null

$lockScript = Join-Path $PSScriptRoot "lock.ps1"
switch ($script:action) {
    "Lock"      { & $lockScript }
    "Log out"   { shutdown.exe /l }
    "Suspend"   {
        Add-Type -AssemblyName System.Windows.Forms
        [System.Windows.Forms.Application]::SetSuspendState('Suspend', $false, $false) | Out-Null
    }
    "Reboot"    { shutdown.exe /r /t 0 }
    "Shut down" { shutdown.exe /s /t 0 }
}
