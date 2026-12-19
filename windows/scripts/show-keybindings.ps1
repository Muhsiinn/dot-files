# Dark WPF keybindings cheat sheet — mirrors rofi/scripts/show-keybindings.sh (Super+Shift+/)
Add-Type -AssemblyName PresentationFramework

$themePath = Join-Path $env:USERPROFILE ".config\anya-rice\theme.json"
$theme = if (Test-Path $themePath) {
    Get-Content $themePath -Raw | ConvertFrom-Json
} else {
    [pscustomobject]@{
        background = "#030906"; surface = "#09160e"; foreground = "#f2f4f2"
        muted = "#84a890"; accent = "#36d878"; accentLight = "#9cffbd"; accentDark = "#176b3a"
    }
}

$bindings = @(
    @("Super + Enter",         "Open WezTerm"),
    @("Super + Space",         "Open Flow Launcher (Rofi equivalent)"),
    @("Super + B",             "Open Firefox"),
    @("Super + E",             "Open Yazi file manager in WezTerm"),
    @("Super + C",             "Open Calculator (Python math REPL)"),
    @("Super + Q",             "Close focused window"),
    @("Super + T",             "Toggle floating (centered)"),
    @("Super + F",             "Toggle fullscreen"),
    @("Super + M",             "Power Menu (Lock / Suspend / Reboot / Shutdown)"),
    @("Super + H/J/K/L",       "Focus window left / down / up / right"),
    @("Super + Shift + H/J/K/L","Move window left / down / up / right"),
    @("Super + Ctrl + H/J/K/L", "Resize window by 40px"),
    @("Super + Alt + V",       "Toggle split direction (horizontal / vertical)"),
    @("Super + 1..0",          "Switch to workspace 1..10"),
    @("Super + Shift + 1..0",  "Move active window to workspace 1..10"),
    @("Super + V",             "Clipboard History (Windows 11 native)"),
    @("Super + Shift + S",     "Screenshot region (Snipping Tool)"),
    @("Print",                 "Screenshot full screen (saved + clipboard)"),
    @("Super + Print",         "Screenshot active window (saved + clipboard)"),
    @("Super + Alt + L",       "Lock screen (safe with Win+L remapped)"),
    @("Super + Alt + N",       "Toggle Night Light"),
    @("Super + Alt + W",       "Switch Rice Theme (5 palettes)"),
    @("Super + Alt + Shift + W","Select Wallpaper"),
    @("Super + Alt + B",       "Toggle Windows taskbar (auto-hide / show)"),
    @("Super + Alt + T",       "Toggle Always-on-Top (AutoHotkey helper)"),
    @("Super + Shift + /",     "Show this keybindings sheet"),
    @("Super + Ctrl + Shift + R","Reload GlazeWM config"),
    @("Alt + H/J/K/L",         "Inside WezTerm: focus pane"),
    @("Alt + Shift + H/J/K/L", "Inside WezTerm: resize pane"),
    @("Alt + Enter / \\",      "Inside WezTerm: split horizontal / vertical"),
    @("Alt + Q / F",           "Inside WezTerm: close / zoom pane")
)

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Title="Anya Keybindings" Width="620" Height="560"
        WindowStartupLocation="CenterScreen" WindowStyle="None" AllowsTransparency="True"
        Background="Transparent" Topmost="True" ShowInTaskbar="False">
    <Border Background="$($theme.background)" BorderBrush="$($theme.accent)" BorderThickness="2" CornerRadius="8" Padding="16">
        <DockPanel>
            <TextBlock DockPanel.Dock="Top" Text="Keybindings (Super = Left Windows Key)  ·  Esc to close"
                       Foreground="$($theme.accentLight)" FontFamily="JetBrainsMono Nerd Font"
                       FontSize="13" FontWeight="Bold" Margin="0,0,0,10"/>
            <ScrollViewer VerticalScrollBarVisibility="Auto">
                <StackPanel Name="Rows"/>
            </ScrollViewer>
        </DockPanel>
    </Border>
</Window>
"@

$window = [Windows.Markup.XamlReader]::Parse($xaml)
$rows = $window.FindName("Rows")
$bc = [System.Windows.Media.BrushConverter]::new()

foreach ($pair in $bindings) {
    $grid = New-Object System.Windows.Controls.Grid
    $grid.Margin = New-Object System.Windows.Thickness(0, 2, 0, 2)
    $col1 = New-Object System.Windows.Controls.ColumnDefinition
    $col1.Width = New-Object System.Windows.GridLength(240)
    $col2 = New-Object System.Windows.Controls.ColumnDefinition
    $grid.ColumnDefinitions.Add($col1)
    $grid.ColumnDefinitions.Add($col2)

    $k = New-Object System.Windows.Controls.TextBlock
    $k.Text = $pair[0]
    $k.FontFamily = "JetBrainsMono Nerd Font"
    $k.FontSize = 12
    $k.FontWeight = "SemiBold"
    $k.Foreground = $bc.ConvertFromString($theme.accent)
    [System.Windows.Controls.Grid]::SetColumn($k, 0)

    $d = New-Object System.Windows.Controls.TextBlock
    $d.Text = $pair[1]
    $d.FontFamily = "JetBrainsMono Nerd Font"
    $d.FontSize = 12
    $d.Foreground = $bc.ConvertFromString($theme.foreground)
    [System.Windows.Controls.Grid]::SetColumn($d, 1)

    $grid.Children.Add($k) | Out-Null
    $grid.Children.Add($d) | Out-Null
    $rows.Children.Add($grid) | Out-Null
}

$window.Add_KeyDown({
    if ($_.Key -eq "Escape") { $window.Close() }
})

$window.ShowDialog() | Out-Null
