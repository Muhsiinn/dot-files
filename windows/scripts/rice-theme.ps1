<#
.SYNOPSIS
    Switches the Windows rice palette among the 5 palettes from rice-theme.py:
    Crimson, Matrix Green, DOS Blue, Gruvbox CRT, Black & White.
.EXAMPLE
    .\rice-theme.ps1 select
    .\rice-theme.ps1 "Matrix Green"
    .\rice-theme.ps1 "Crimson"
#>
param(
    [string]$Action = "select"
)

$ErrorActionPreference = "Stop"

$Themes = [ordered]@{
    "Crimson" = [ordered]@{
        id = "crimson"; name = "Crimson"
        background = "#13080d"; surface = "#26151c"; surfaceAlt = "#321b24"
        foreground = "#f2e9ec"; muted = "#b59ea5"
        accent = "#df7188"; accentLight = "#ffb6c4"; accentDark = "#9e4757"
        yellow = "#ffd17c"; green = "#9d6c78"; blue = "#9a6e89"
        opaque = $false; cursorTheme = "Bibata-Material-Pink-Rose"
    }
    "Matrix Green" = [ordered]@{
        id = "matrix-green"; name = "Matrix Green"
        background = "#030906"; surface = "#09160e"; surfaceAlt = "#102319"
        foreground = "#f2f4f2"; muted = "#84a890"
        accent = "#36d878"; accentLight = "#9cffbd"; accentDark = "#176b3a"
        yellow = "#9cffbd"; green = "#70c987"; blue = "#7cb69a"
        opaque = $true; cursorTheme = "Bibata-Material-Lime"
    }
    "DOS Blue" = [ordered]@{
        id = "dos-blue"; name = "DOS Blue"
        background = "#07101f"; surface = "#0d1b32"; surfaceAlt = "#142747"
        foreground = "#f4f7ff"; muted = "#9aacc8"
        accent = "#70b7ff"; accentLight = "#d8edff"; accentDark = "#285b9c"
        yellow = "#dce8f7"; green = "#91c7eb"; blue = "#83a598"
        opaque = $true; cursorTheme = "Bibata-Material-Deep-Blue"
    }
    "Gruvbox CRT" = [ordered]@{
        id = "gruvbox-crt"; name = "Gruvbox CRT"
        background = "#282828"; surface = "#3c3836"; surfaceAlt = "#504945"
        foreground = "#ebdbb2"; muted = "#bdae93"
        accent = "#fabd2f"; accentLight = "#fe8019"; accentDark = "#d65d0e"
        yellow = "#fabd2f"; green = "#b8bb26"; blue = "#83a598"
        opaque = $true; cursorTheme = "Bibata-Material-Apricot"
    }
    "Black & White" = [ordered]@{
        id = "black-white"; name = "Black & White"
        background = "#080808"; surface = "#1b1b1b"; surfaceAlt = "#303030"
        foreground = "#f4f4f4"; muted = "#a5a5a5"
        accent = "#d5d5d5"; accentLight = "#ffffff"; accentDark = "#686868"
        yellow = "#e4e4e4"; green = "#bdbdbd"; blue = "#909090"
        opaque = $false; cursorTheme = "Bibata-Material-Grey"
    }
}

function Hex-ToRgba {
    param([string]$Hex, [double]$Alpha)
    $h = $Hex.TrimStart('#')
    $r = [Convert]::ToInt32($h.Substring(0, 2), 16)
    $g = [Convert]::ToInt32($h.Substring(2, 2), 16)
    $b = [Convert]::ToInt32($h.Substring(4, 2), 16)
    return "rgba($r, $g, $b, $Alpha)"
}

function Write-Utf8NoBom {
    param([string]$Path, [string]$Content)
    [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
}

function Apply-Theme {
    param([string]$Name)
    if (-not $Themes.Contains($Name)) {
        Write-Error "Unknown theme '$Name'. Valid options: $($Themes.Keys -join ', ')"
        return
    }
    $t = $Themes[$Name]
    $homeDir = $env:USERPROFILE

    # 1. Write ~/.config/anya-rice/theme.json (read live by Neovim & WezTerm)
    $themeDir = Join-Path $homeDir ".config\anya-rice"
    New-Item -ItemType Directory -Force -Path $themeDir | Out-Null
    $themeFile = Join-Path $themeDir "theme.json"
    Write-Utf8NoBom -Path $themeFile -Content ($t | ConvertTo-Json -Depth 4)

    # 2. Write YASB rice-theme.css (hot-reloaded automatically by YASB)
    $yasbDir = Join-Path $homeDir ".config\yasb"
    if (Test-Path $yasbDir) {
        $barAlpha = if ($t.opaque) { 0.94 } else { 0.80 }
        $barBg = Hex-ToRgba -Hex $t.background -Alpha $barAlpha
        $mutedDim = Hex-ToRgba -Hex $t.muted -Alpha 0.65
        $css = @"
:root {
  --anya-background: $($t.background);
  --anya-bar-bg: $barBg;
  --anya-surface: $($t.surface);
  --anya-surface-alt: $($t.surfaceAlt);
  --anya-hover-bg: $($t.surfaceAlt);
  --anya-foreground: $($t.foreground);
  --anya-muted: $($t.muted);
  --anya-muted-dim: $mutedDim;
  --anya-accent: $($t.accent);
  --anya-accent-light: $($t.accentLight);
  --anya-accent-dark: $($t.accentDark);
  --anya-yellow: $($t.yellow);
  --anya-green: $($t.green);
  --anya-blue: $($t.blue);
}
"@
        Write-Utf8NoBom -Path (Join-Path $yasbDir "rice-theme.css") -Content $css
    }

    # 3. Update GlazeWM border colors and reload config
    $glazeConfig = Join-Path $homeDir ".glzr\glazewm\config.yaml"
    if (Test-Path $glazeConfig) {
        $content = Get-Content -Path $glazeConfig -Raw
        $content = $content -replace "color:\s*'#[0-9a-fA-F]{6}'\s*#\s*rice-theme:accentDark\b", "color: '$($t.accentDark)' # rice-theme:accentDark"
        $content = $content -replace "color:\s*'#[0-9a-fA-F]{6}'\s*#\s*rice-theme:accent\b", "color: '$($t.accent)' # rice-theme:accent"
        Write-Utf8NoBom -Path $glazeConfig -Content $content
        if (Get-Command glazewm -ErrorAction SilentlyContinue) {
            Start-Process glazewm -ArgumentList "command", "wm-reload-config" -WindowStyle Hidden -ErrorAction SilentlyContinue
        }
    }

    # 4. Update Flow Launcher custom theme (if installed)
    $flowThemePath = Join-Path $env:APPDATA "FlowLauncher\Themes\AnyaRice.xaml"
    if (Test-Path (Split-Path $flowThemePath -Parent)) {
        $xamlBg = "#E6" + $t.background.TrimStart('#')
        $xaml = @"
<ResourceDictionary
    xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    xmlns:system="clr-namespace:System;assembly=mscorlib">

    <ResourceDictionary.MergedDictionaries>
        <ResourceDictionary Source="pack://application:,,,/Themes/Base.xaml" />
    </ResourceDictionary.MergedDictionaries>

    <system:String x:Key="ThemeName">AnyaRice</system:String>

    <SolidColorBrush x:Key="Color00B" Color="$($t.background)" />
    <SolidColorBrush x:Key="Color01B" Color="$($t.surface)" />
    <SolidColorBrush x:Key="Color02B" Color="$($t.surfaceAlt)" />
    <SolidColorBrush x:Key="Color03B" Color="$($t.accentDark)" />
    <SolidColorBrush x:Key="Color04B" Color="$($t.muted)" />
    <SolidColorBrush x:Key="Color05B" Color="$($t.foreground)" />
    <SolidColorBrush x:Key="Color06B" Color="$($t.accent)" />
    <SolidColorBrush x:Key="Color07B" Color="$($t.accentLight)" />

    <Style x:Key="QueryBoxStyle" BasedOn="{StaticResource BaseQueryBoxStyle}" TargetType="{x:Type TextBox}">
        <Setter Property="Foreground" Value="$($t.foreground)" />
        <Setter Property="CaretBrush" Value="$($t.accent)" />
        <Setter Property="FontFamily" Value="JetBrainsMono Nerd Font" />
    </Style>

    <Style x:Key="WindowBorderStyle" BasedOn="{StaticResource BaseWindowBorderStyle}" TargetType="{x:Type Border}">
        <Setter Property="BorderThickness" Value="2" />
        <Setter Property="BorderBrush" Value="$($t.accent)" />
        <Setter Property="Background" Value="$xamlBg" />
        <Setter Property="CornerRadius" Value="6" />
    </Style>

    <Style x:Key="ItemTitleStyle" BasedOn="{StaticResource BaseItemTitleStyle}" TargetType="{x:Type TextBlock}">
        <Setter Property="Foreground" Value="$($t.foreground)" />
        <Setter Property="FontFamily" Value="JetBrainsMono Nerd Font" />
    </Style>

    <Style x:Key="ItemSubTitleStyle" BasedOn="{StaticResource BaseItemSubTitleStyle}" TargetType="{x:Type TextBlock}">
        <Setter Property="Foreground" Value="$($t.muted)" />
        <Setter Property="FontFamily" Value="JetBrainsMono Nerd Font" />
    </Style>

    <Style x:Key="ItemTitleSelectedStyle" BasedOn="{StaticResource BaseItemTitleSelectedStyle}" TargetType="{x:Type TextBlock}">
        <Setter Property="Foreground" Value="$($t.accentLight)" />
        <Setter Property="FontFamily" Value="JetBrainsMono Nerd Font" />
    </Style>

    <Style x:Key="ItemSubTitleSelectedStyle" BasedOn="{StaticResource BaseItemSubTitleSelectedStyle}" TargetType="{x:Type TextBlock}">
        <Setter Property="Foreground" Value="$($t.foreground)" />
        <Setter Property="FontFamily" Value="JetBrainsMono Nerd Font" />
    </Style>

    <Style x:Key="SelectedItemStyle" BasedOn="{StaticResource BaseSelectedItemStyle}" TargetType="{x:Type Border}">
        <Setter Property="Background" Value="$($t.surfaceAlt)" />
        <Setter Property="BorderBrush" Value="$($t.accent)" />
        <Setter Property="BorderThickness" Value="2,0,0,0" />
        <Setter Property="CornerRadius" Value="4" />
    </Style>

    <Style x:Key="WindowStyle" BasedOn="{StaticResource BaseWindowStyle}" TargetType="{x:Type Window}">
        <Setter Property="Background" Value="Transparent" />
    </Style>
</ResourceDictionary>
"@
        Write-Utf8NoBom -Path $flowThemePath -Content $xaml
    }

    # 5. Update WezTerm touch (automatically_reload_config picks up theme.json)
    $wezCfg = Join-Path $homeDir ".wezterm.lua"
    if (Test-Path $wezCfg) {
        (Get-Item $wezCfg).LastWriteTime = Get-Date
    }
}

if ($Action -eq "select") {
    Add-Type -AssemblyName PresentationFramework

    $themePath = Join-Path $env:USERPROFILE ".config\anya-rice\theme.json"
    $cur = if (Test-Path $themePath) { Get-Content $themePath -Raw | ConvertFrom-Json } else { $Themes["Matrix Green"] }

    $xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Title="Anya Rice Theme" Width="320" SizeToContent="Height"
        WindowStartupLocation="CenterScreen" WindowStyle="None" AllowsTransparency="True"
        Background="Transparent" Topmost="True" ShowInTaskbar="False">
    <Border Background="$($cur.background)" BorderBrush="$($cur.accent)" BorderThickness="2" CornerRadius="8" Padding="14">
        <StackPanel>
            <TextBlock Text="Select Rice Theme  ·  Esc to cancel" Foreground="$($cur.accentLight)"
                       FontFamily="JetBrainsMono Nerd Font" FontSize="12" FontWeight="Bold" Margin="0,0,0,10"/>
            <StackPanel Name="Buttons"/>
        </StackPanel>
    </Border>
</Window>
"@
    $window = [Windows.Markup.XamlReader]::Parse($xaml)
    $panel = $window.FindName("Buttons")
    $script:chosen = $null

    foreach ($name in $Themes.Keys) {
        $t = $Themes[$name]
        $btn = New-Object System.Windows.Controls.Button
        $btn.Content = "●  $name"
        $btn.FontFamily = "JetBrainsMono Nerd Font"
        $btn.FontSize = 13
        $btn.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($t.accentLight)
        $btn.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($t.surface)
        $btn.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($t.accentDark)
        $btn.BorderThickness = New-Object System.Windows.Thickness(1)
        $btn.Padding = New-Object System.Windows.Thickness(10, 7, 10, 7)
        $btn.Margin = New-Object System.Windows.Thickness(0, 0, 0, 6)
        $btn.HorizontalContentAlignment = "Left"
        $btn.Cursor = "Hand"
        $captured = $name
        $btn.Add_Click({
            $script:chosen = $captured
            $window.Close()
        }.GetNewClosure())
        $panel.Children.Add($btn) | Out-Null
    }

    $window.Add_KeyDown({
        if ($_.Key -eq "Escape") { $window.Close() }
    })

    $window.ShowDialog() | Out-Null
    if ($script:chosen) {
        Apply-Theme -Name $script:chosen
    }
}
elseif ($Action -eq "list") {
    $Themes.Keys
}
else {
    Apply-Theme -Name $Action
}
