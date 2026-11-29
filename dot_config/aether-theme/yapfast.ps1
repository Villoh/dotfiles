# Merges the theme Aether renders (templates/yapfast.json.in) into Yapfast's layout.json as the custom theme
# "Aether" and selects it. Port of dot_config/matugen/dms/scripts/yapfast.sh; run by
# dot_config/caelestia/user/mods/Yapfast.qml. Yapfast rewrites layout.json from memory, so this waits for it to exit.
param(
    [string]$ThemePath = "$env:LOCALAPPDATA\aether-theme\yapfast.json",
    [string]$LayoutPath = "$env:LOCALAPPDATA\yapfast\Yapfast\data\layout.json",
    [string]$ProcessName = 'yapfast'
)
$ErrorActionPreference = 'Stop'

# One waiter is enough: it reads the theme after its wait, so it applies the latest one.
$mutex = [Threading.Mutex]::new($false, "Local\aether-theme-$ProcessName")
if (-not $mutex.WaitOne(0)) { exit 0 }

while ($app = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue) {
    $app | Wait-Process -ErrorAction SilentlyContinue
}

# Nothing to theme (Yapfast never ran) or nothing to apply yet.
if (-not ((Test-Path $LayoutPath) -and (Test-Path $ThemePath))) { exit 0 }

$theme = Get-Content -Raw $ThemePath | ConvertFrom-Json -AsHashtable -DateKind String
$layout = Get-Content -Raw $LayoutPath | ConvertFrom-Json -AsHashtable -DateKind String

# Keep the id of an existing theme of that name; otherwise take the next free custom:N.
$custom = @($layout.custom_themes | Where-Object { $_ })
$id = ($custom | Where-Object { $_.name -eq $theme.name } | Select-Object -First 1).id
if (-not $id) {
    $max = $custom | ForEach-Object { if ($_.id -match '^custom:(\d+)$') { [int]$Matches[1] } } |
        Measure-Object -Maximum
    $id = "custom:$([int]$max.Maximum + 1)"
}
$theme.id = $id
$layout.custom_themes = @($custom | Where-Object { $_.name -ne $theme.name }) + $theme
$layout.theme = $id

$temporary = "$LayoutPath.tmp"
$layout | ConvertTo-Json -Depth 100 -Compress | Set-Content -NoNewline $temporary
Move-Item -Force $temporary $LayoutPath
