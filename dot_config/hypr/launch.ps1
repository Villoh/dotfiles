# Opens an app by the name it has in the Start Menu: classic installers, MSIX apps and the shortcuts the
# mise script makes alike. Used by the apps keys of hyprland.conf (explorer takes the id Get-StartApps gives).
param([Parameter(Mandatory)][string]$Name)
$app = Get-StartApps | Where-Object { $_.Name -like "$Name*" } | Select-Object -First 1
if ($app) { Start-Process explorer.exe "shell:AppsFolder\$($app.AppID)" }
