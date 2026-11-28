# Fills the templates in ./templates with Aether's current colours.
#
# Source: Caelestia's scheme.json (~/.local/state/caelestia/scheme.json, rewritten every time the
# wallpaper or the mode changes). Names missing from it, and a missing file, fall back to
# default.json (Vercel Geist), so every output always exists.
# Output: %LOCALAPPDATA%\aether-theme\<template name without .in>. Not in the repo, so git stays clean.
#
# Update-Theme.ps1          writes the outputs once
# Update-Theme.ps1 -Watch   writes them, then again every time scheme.json changes (started at logon)
#
# A template is any text with {{ name }} placeholders. A name is a key of scheme.json "colours"
# (primary, onSurface, surfaceContainerHigh, term0 ... term15); it becomes #rrggbb.
param(
    [switch]$Watch,
    [string]$Scheme,
    [string]$Out
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Scheme) {
    $state = if ($env:XDG_STATE_HOME) { $env:XDG_STATE_HOME } else { Join-Path $HOME '.local/state' }
    $Scheme = Join-Path $state 'caelestia/scheme.json'
}
if (-not $Out) { $Out = Join-Path $env:LOCALAPPDATA 'aether-theme' }

function Read-Colours([string]$Path) {
    $map = @{}
    $json = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    foreach ($p in $json.colours.PSObject.Properties) { $map[$p.Name] = ([string]$p.Value).TrimStart('#') }
    $map
}

function Update-Theme {
    $colours = Read-Colours (Join-Path $here 'default.json')
    if (Test-Path -LiteralPath $Scheme) {
        try {
            $live = Read-Colours $Scheme
            foreach ($k in $live.Keys) { $colours[$k] = $live[$k] }
        } catch {
            # Caelestia writes the file in place: a half-written read fails, the next change retries.
            Write-Warning "scheme.json not readable, keeping the defaults: $($_.Exception.Message)"
        }
    }
    New-Item -ItemType Directory -Force -Path $Out | Out-Null
    $utf8 = New-Object System.Text.UTF8Encoding($false) # no BOM: Alacritty's TOML parser rejects it
    foreach ($tpl in Get-ChildItem -LiteralPath (Join-Path $here 'templates') -Filter '*.in' -File) {
        $missing = New-Object System.Collections.Generic.List[string]
        $text = [regex]::Replace([IO.File]::ReadAllText($tpl.FullName), '\{\{\s*([A-Za-z0-9_]+)\s*\}\}', {
            param($m)
            $name = $m.Groups[1].Value
            if ($colours.ContainsKey($name)) { return '#' + $colours[$name] }
            $missing.Add($name); return $m.Value
        })
        if ($missing.Count) {
            Write-Warning "$($tpl.Name): unknown colour(s) $($missing -join ', '), file skipped"
            continue
        }
        $dest = Join-Path $Out ($tpl.Name -replace '\.in$', '')
        # Only write on change: apps that watch their theme file reload on every write.
        if ((Test-Path -LiteralPath $dest) -and ([IO.File]::ReadAllText($dest) -ceq $text)) { continue }
        $tmp = "$dest.tmp"
        [IO.File]::WriteAllText($tmp, $text, $utf8)
        Move-Item -LiteralPath $tmp -Destination $dest -Force
    }
}

Update-Theme
if (-not $Watch) { return }

# One watcher per session.
$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\AetherThemeWatch', [ref]$created)
if (-not $created) { return }

$dir = Split-Path -Parent $Scheme
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$fsw = New-Object System.IO.FileSystemWatcher $dir, (Split-Path -Leaf $Scheme)
$fsw.NotifyFilter = 'LastWrite, FileName, Size'
$fsw.EnableRaisingEvents = $true
while ($true) {
    [void]$fsw.WaitForChanged([System.IO.WatcherChangeTypes]::All)
    Start-Sleep -Milliseconds 400 # let the writer finish, and merge the burst of events into one run
    try { Update-Theme } catch { Write-Warning $_.Exception.Message }
}
