# Starts and switches the Windows desktop. Two modes, never both at once:
#
#   full    Aether: its shell (Caelestia.exe) starts AetherWM itself.
#   tiling  AetherWM alone on hypr\tiling.conf, with the Windows taskbar and Start menu.
#
#   desktop.ps1 status          the saved mode, what is running, what starts at logon
#   desktop.ps1 full|tiling     switch now and at the next logon
#   desktop.ps1 start           start the saved mode (the logon entry runs this)
#   desktop.ps1 register        own the logon entry (replaces Aether's "Start with Windows")
#
# Both modes need Aether installed: its setup builds AetherWM. Windows PowerShell 5.1 and PowerShell 7.
param(
    [ValidateSet('status', 'full', 'tiling', 'start', 'register')]
    [string]$Command = 'status'
)

$ErrorActionPreference = 'Stop'

$aetherDir = "$env:LOCALAPPDATA\Programs\Aether Shell"
$shell     = "$aetherDir\Caelestia.exe"
$wm        = "$env:LOCALAPPDATA\AetherShell\aetherwm\bin\aetherwm.exe"
$wmc       = "$env:LOCALAPPDATA\AetherShell\aetherwm\bin\aetherwmc.exe"
$tiling    = "$HOME\.config\hypr\tiling.conf"
$state     = "$env:LOCALAPPDATA\dotfiles-desktop\mode"   # per machine, not tracked
$runKey    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'

function Get-Mode {
    if (Test-Path $state) {
        $mode = (Get-Content $state -Raw).Trim()
        if ($mode -in 'full', 'tiling') { return $mode }
    }
    'full'
}

function Save-Mode([string]$Mode) {
    New-Item -ItemType Directory -Force -Path (Split-Path $state) | Out-Null
    Set-Content -Path $state -Value $Mode -Encoding ASCII
}

function Test-Running([string]$Name) { [bool](Get-Process -Name $Name -ErrorAction SilentlyContinue) }

function Wait-Gone([string]$Name, [int]$Seconds = 20) {
    $until = (Get-Date).AddSeconds($Seconds)
    while (Test-Running $Name) {
        if ((Get-Date) -gt $until) { throw "$Name is still running after $Seconds s: close it and try again" }
        Start-Sleep -Milliseconds 500
    }
}

# A program without a window of its own: conhost --headless keeps Windows Terminal from opening one.
function Start-Headless([string]$Exe, [string]$Arguments, [hashtable]$Environment = @{}) {
    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = "$env:SystemRoot\System32\conhost.exe"
    $info.Arguments = "--headless `"$Exe`" $Arguments"
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    foreach ($key in $Environment.Keys) { $info.EnvironmentVariables[$key] = $Environment[$key] }
    [void][System.Diagnostics.Process]::Start($info)
}

function Stop-Shell {
    if (-not (Test-Running 'Caelestia')) { return }
    Start-Process -FilePath $shell -ArgumentList '--stop'
    Wait-Gone 'Caelestia'
}

function Stop-Wm {
    if (-not (Test-Running 'aetherwm')) { return }
    & $wmc stop | Out-Null   # restores the windows it had hidden
    Wait-Gone 'aetherwm'
}

# The shell hides the taskbar: make sure it is back when the shell is gone.
function Show-Taskbar {
    if (-not ('DesktopSwitch.Taskbar' -as [type])) {
        Add-Type -Namespace DesktopSwitch -Name Taskbar -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, string title);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr window, int command);
'@
    }
    foreach ($class in 'Shell_TrayWnd', 'Shell_SecondaryTrayWnd') {
        $window = [IntPtr]::Zero
        while (($window = [DesktopSwitch.Taskbar]::FindWindowEx([IntPtr]::Zero, $window, $class, $null)) -ne [IntPtr]::Zero) {
            [void][DesktopSwitch.Taskbar]::ShowWindow($window, 5)   # SW_SHOW
        }
    }
}

function Assert-Installed([string]$Mode) {
    $needed = if ($Mode -eq 'full') { @($shell) } else { @($wm, $wmc, $tiling) }
    foreach ($path in $needed) {
        if (-not (Test-Path $path)) { throw "$Mode mode needs $path (install Aether with AetherWM, then chezmoi apply)" }
    }
}

function Start-Full {
    if (-not (Test-Running 'Caelestia')) { Start-Process -FilePath $shell }
}

function Start-Tiling {
    if (-not (Test-Running 'aetherwm')) {
        $arguments = '--hyprland'
        $settings = "$HOME\.config\caelestia\windows.json"
        if ((Test-Path $settings) -and (Get-Content $settings -Raw | ConvertFrom-Json).hyprlandAlt) {
            $arguments += ' --hyprland-alt'
        }
        Start-Headless $wm $arguments @{ HYPRLAND_CONFIG = $tiling; CAELESTIA_PACKAGE_DIR = $aetherDir }
    }
}

function Remove-ShellAutostart {
    Remove-ItemProperty -Path $runKey -Name 'Caelestia' -ErrorAction SilentlyContinue
}

function Register-Logon {
    $link = Join-Path ([Environment]::GetFolderPath('Startup')) 'Desktop.lnk'
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
    $shortcut.TargetPath = "$env:SystemRoot\System32\conhost.exe"
    $shortcut.Arguments = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" start"
    $shortcut.Save()
    Remove-ShellAutostart
    Write-Host "Logon entry: $link"
}

switch ($Command) {
    'status' {
        Write-Host "Mode:      $(Get-Mode)"
        foreach ($name in 'Caelestia', 'aetherwm') {
            Write-Host ("{0,-14} {1}" -f $name, $(if (Test-Running $name) { 'running' } else { '-' }))
        }
        $link = Join-Path ([Environment]::GetFolderPath('Startup')) 'Desktop.lnk'
        Write-Host "Logon entry:   $(if (Test-Path $link) { 'Desktop.lnk' } else { 'not registered' })"
        if (Get-ItemProperty -Path $runKey -Name 'Caelestia' -ErrorAction SilentlyContinue) {
            Write-Warning 'Aether also starts itself ("Start with Windows"): run "desktop register"'
        }
    }
    'register' { Register-Logon }
    'start' {
        $mode = Get-Mode
        Assert-Installed $mode
        Remove-ShellAutostart
        if ($mode -eq 'full') { Start-Full } else { Stop-Shell; Start-Tiling }
    }
    default {
        Assert-Installed $Command   # before closing anything
        Remove-ShellAutostart
        if ($Command -eq 'tiling') {
            Stop-Shell
            Stop-Wm
            Show-Taskbar
            Save-Mode $Command
            Start-Tiling
        } elseif (-not ((Get-Mode) -eq 'full' -and (Test-Running 'Caelestia'))) {
            Stop-Wm          # the shell starts its own
            Save-Mode $Command
            Start-Full
        }
        Write-Host "Desktop: $Command"
    }
}
