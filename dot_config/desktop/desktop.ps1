# Starts and switches the Windows desktop. Two modes, never both at once:
#
#   full    AetherWM on hyprland.conf, then Aether's shell (Caelestia.exe).
#   tiling  AetherWM alone on hypr\tiling.conf, with the Windows taskbar and Start menu.
#
#   desktop.ps1 status          the saved mode, what is running, what starts at logon
#   desktop.ps1 full|tiling     switch now and at the next logon
#   desktop.ps1 start           start the saved mode (the logon task runs this)
#   desktop.ps1 register        own the logon task, asks for UAC (replaces Aether's "Start with Windows")
#   desktop.ps1 defender-on     opt in: Defender stops scanning what the shell opens (loads in 6 s, not 30); UAC
#   desktop.ps1 defender-off    scan it again; UAC
#
# Both modes need Aether installed: its setup builds AetherWM. Windows PowerShell 5.1 and PowerShell 7.
param(
    [ValidateSet('status', 'full', 'tiling', 'start', 'register', 'defender-on', 'defender-off')]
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
$task      = 'Desktop'
$log       = "$env:LOCALAPPDATA\dotfiles-desktop\desktop.log"   # what the logon task did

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

function Write-Log([string]$Message) {
    New-Item -ItemType Directory -Force -Path (Split-Path $log) | Out-Null
    Add-Content -Path $log -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message"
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

function Import-Taskbar {
    if (-not ('DesktopSwitch.Taskbar' -as [type])) {
        Add-Type -Namespace DesktopSwitch -Name Taskbar -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, string title);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr window, int command);
'@
    }
}

# At logon this runs before Explorer is ready, and a window manager started then holds a stale desktop.
function Wait-Taskbar([int]$Seconds = 60) {
    Import-Taskbar
    $until = (Get-Date).AddSeconds($Seconds)
    while ([DesktopSwitch.Taskbar]::FindWindowEx([IntPtr]::Zero, [IntPtr]::Zero, 'Shell_TrayWnd', $null) -eq [IntPtr]::Zero) {
        if ((Get-Date) -gt $until) { return }
        Start-Sleep -Milliseconds 500
    }
}

# The shell hides the taskbar: make sure it is back when the shell is gone.
function Show-Taskbar {
    Import-Taskbar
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

function Get-ShellSettings {
    $file = "$HOME\.config\caelestia\windows.json"
    if (Test-Path $file) { Get-Content $file -Raw | ConvertFrom-Json }
}

function Start-Wm([hashtable]$Environment = @{}) {
    if (Test-Running 'aetherwm') { return }
    $arguments = '--hyprland'
    if ((Get-ShellSettings).hyprlandAlt) { $arguments += ' --hyprland-alt' }
    Start-Headless $wm $arguments $Environment
}

# Stay until it is up: the logon task once ended within a second of the start and left no window manager
# (cause unknown), and a task shows no error.
function Confirm-Wm([hashtable]$Environment = @{}) {
    Start-Sleep -Seconds 5
    if (Test-Running 'aetherwm') { return }
    Write-Log 'aetherwm was gone 5 s after its start: starting it again'
    Start-Wm $Environment
    Start-Sleep -Seconds 5
    if (-not (Test-Running 'aetherwm')) { throw 'aetherwm does not stay up: see %TEMP%\komorebi_plaintext.log*' }
}

# The window manager first: Aether 2.2.0 does not always start it with the shell, and finds a running one.
function Start-Full {
    $tile = (Get-ShellSettings).hyprlandWm -and (Test-Path $wm)   # off in Aether's settings: left off
    if ($tile) { Start-Wm }
    if (-not (Test-Running 'Caelestia')) { Start-Process -FilePath $shell }
    if ($tile) { Confirm-Wm }
}

function Start-Tiling {
    $environment = @{ HYPRLAND_CONFIG = $tiling; CAELESTIA_PACKAGE_DIR = $aetherDir }
    Start-Wm $environment
    Confirm-Wm $environment
}

function Remove-ShellAutostart {
    Remove-ItemProperty -Path $runKey -Name 'Caelestia' -ErrorAction SilentlyContinue
}

# A logon task, not a Startup shortcut: Windows runs those only after every "Run" program, 40 s into the session.
# Registering a logon task takes an administrator, so that step alone runs elevated.
function Register-Logon {
    $user = "$env:USERDOMAIN\$env:USERNAME"
    $arguments = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" start"
    $register = {
        param($name, $user, $arguments)
        $ErrorActionPreference = 'Stop'
        # Priority 4: a task defaults to below normal, which the desktop it starts would inherit.
        Register-ScheduledTask -TaskName $name -Force `
            -Action (New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\conhost.exe" -Argument $arguments) `
            -Trigger (New-ScheduledTaskTrigger -AtLogOn -User $user) `
            -Principal (New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited) `
            -Settings (New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                -ExecutionTimeLimit ([TimeSpan]::Zero) -Priority 4) | Out-Null
    }
    $quoted = (@($task, $user, $arguments) | ForEach-Object { "'" + $_.Replace("'", "''") + "'" }) -join ' '
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes("& {$register} $quoted"))
    $process = Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -Wait -PassThru `
        -ArgumentList '-NoProfile', '-EncodedCommand', $encoded
    if ($process.ExitCode -ne 0) { throw "the logon task was not registered (exit code $($process.ExitCode))" }
    Remove-Item (Join-Path ([Environment]::GetFolderPath('Startup')) 'Desktop.lnk') -ErrorAction SilentlyContinue
    Remove-ShellAutostart
    Write-Host "Logon task: $task"
}

# Defender scans every file the shell opens, which makes it load in about 30 s instead of 6. Excluding its process
# only (no folder) is enough; files other programs open are still scanned. Opt-in: it lowers protection.
function Set-DefenderExclusion([string]$Verb) {
    $process = "$aetherDir\qs\qsw.exe".Replace("'", "''")
    $command = "`$ErrorActionPreference = 'Stop'; $Verb-MpPreference -ExclusionProcess '$process'"
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))
    $elevated = Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -Wait -PassThru `
        -ArgumentList '-NoProfile', '-EncodedCommand', $encoded
    if ($elevated.ExitCode -ne 0) { throw "Defender was not changed (exit code $($elevated.ExitCode))" }
    Write-Host "Defender exclusion of qsw.exe: $Verb done"
}

switch ($Command) {
    'defender-on' { Assert-Installed 'full'; Set-DefenderExclusion 'Add' }
    'defender-off' { Set-DefenderExclusion 'Remove' }
    'status' {
        Write-Host "Mode:      $(Get-Mode)"
        foreach ($name in 'Caelestia', 'aetherwm') {
            Write-Host ("{0,-14} {1}" -f $name, $(if (Test-Running $name) { 'running' } else { '-' }))
        }
        $registered = Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
        Write-Host "Logon task:    $(if ($registered) { $task } else { 'not registered' })"
        if (Get-ItemProperty -Path $runKey -Name 'Caelestia' -ErrorAction SilentlyContinue) {
            Write-Warning 'Aether also starts itself ("Start with Windows"): run "desktop register"'
        }
    }
    'register' { Register-Logon }
    'start' {
        $mode = Get-Mode
        try {
            Assert-Installed $mode
            Remove-ShellAutostart
            Wait-Taskbar
            if ($mode -eq 'full') { Start-Full } else { Stop-Shell; Start-Tiling }
            Write-Log "start $mode ok"
        } catch {
            Write-Log "start $mode failed: $($_.Exception.Message)"
            throw
        }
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
            Stop-Wm          # it runs on tiling.conf
            Save-Mode $Command
            Start-Full
        }
        Write-Host "Desktop: $Command"
    }
}
