# desktop status | full | tiling: switch between Aether and AetherWM alone (~/.config/desktop/desktop.ps1).
function desktop {
    param([ValidateSet('status', 'full', 'tiling', 'start', 'register')][string]$Command = 'status')
    $script = Join-Path $HOME '.config\desktop\desktop.ps1'
    if (-not (Test-Path $script)) { Write-Warning "$script is missing (Aether module off?)"; return }
    & $script $Command
}
