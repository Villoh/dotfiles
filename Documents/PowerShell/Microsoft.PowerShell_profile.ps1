# Migrated by Pretty PowerShell setup
# Migration date: 2026-05-21 18:00:12 +02:00
# Repo-managed logic lives in standalone PrettyPowerShell.ps1
# Previous main profile backup: C:\Users\mikel\Documents\PowerShell\Backups\20260521-180005\Microsoft.PowerShell_profile.ps1
# Previous custom profile backup: C:\Users\mikel\Documents\PowerShell\Backups\20260521-180005\profile.ps1

# Pretty PowerShell loader
$PrettyPowerShell = Join-Path $PSScriptRoot 'PrettyPowerShell\PrettyPowerShell.ps1'
if (Test-Path $PrettyPowerShell) {
    . $PrettyPowerShell
}

# ---- BEGIN MIGRATED USER CUSTOMIZATIONS ----

# Load PATH (for alacritty); preserve paths injected into Herdr panes.
$HerdrPath = if ($env:HERDR_ENV -eq "1") { $env:PATH -split ";" }
$env:PATH = [System.Environment]::GetEnvironmentVariable("PATH", "Machine") + ";" +
            [System.Environment]::GetEnvironmentVariable("PATH", "User")
if ($HerdrPath) {
    $env:PATH = (($HerdrPath + ($env:PATH -split ";") | Select-Object -Unique) -join ";")
}

# Alacritty without decorations is a square window and hides komorebi's rounded
# border in the corners. Round it and drop the grey DWM outline that comes with it.
# shortcut: one window per Alacritty process, `alacritty msg create-window` would need EnumWindows.
$AlacrittyProcess = (Get-Process -Id $PID).Parent
if ($AlacrittyProcess.Name -eq "alacritty") {
    Add-Type -Namespace Win32 -Name Dwm -MemberDefinition '[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribute, ref int value, int size);'
    $hwnd = $AlacrittyProcess.MainWindowHandle
    $round = 2   # DWMWA_WINDOW_CORNER_PREFERENCE (33) = DWMWCP_ROUND
    $none = -2   # DWMWA_BORDER_COLOR (34) = DWMWA_COLOR_NONE
    $null = [Win32.Dwm]::DwmSetWindowAttribute($hwnd, 33, [ref]$round, 4)
    $null = [Win32.Dwm]::DwmSetWindowAttribute($hwnd, 34, [ref]$none, 4)

    # Alacritty inherits the launcher's directory, System32 for some of them.
    if ($PWD.Path -eq [Environment]::SystemDirectory) { Set-Location $HOME }
}

# Mise: activate project-local tool versions
if (Get-Command mise -ErrorAction SilentlyContinue) {
    (& mise activate pwsh) | Out-String | Invoke-Expression
}

# Terminal Icons
Import-Module -Name Terminal-Icons

$PSUserPath = Split-Path $PROFILE

# Source Functions, Completions and Secrets
@("Functions", "Completions", "Secrets") | ForEach-Object {
    Get-ChildItem "$PSUserPath\$_\*.ps1" -ErrorAction SilentlyContinue | ForEach-Object { . $_ }
}

# Winget Completions
Register-ArgumentCompleter -Native -CommandName winget -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)
    [Console]::InputEncoding = [Console]::OutputEncoding = $OutputEncoding = [System.Text.Utf8Encoding]::new()
    $Local:word = $wordToComplete.Replace('"', '""')
    $Local:ast = $commandAst.ToString().Replace('"', '""')
    winget complete --word="$Local:word" --commandline "$Local:ast" --position $cursorPosition |
        ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
}

# ---- END MIGRATED USER CUSTOMIZATIONS ----
