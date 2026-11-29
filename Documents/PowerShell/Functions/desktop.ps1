# desktop status | full | tiling: switch between Aether and AetherWM alone (~/.config/desktop/desktop.ps1).
# desktop defender-on | defender-off: opt in or out of the Defender exclusion that speeds up the shell.
function desktop {
    param([ValidateSet('status', 'full', 'tiling', 'start', 'register', 'defender-on', 'defender-off')][string]$Command = 'status')
    $script = Join-Path $HOME '.config\desktop\desktop.ps1'
    if (-not (Test-Path $script)) { Write-Warning "$script is missing (Aether module off?)"; return }
    & $script $Command
}
