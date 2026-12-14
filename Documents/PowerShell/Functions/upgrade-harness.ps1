# upgrade-harness.ps1

function Invoke-HarnessUpgrade {
    Invoke-SkillsUpgrade
    Invoke-Context7Upgrade
    Invoke-CavemanUpgrade
    Invoke-PonytailUpgrade
    Invoke-RtkUpgrade
    Invoke-HeadroomUpgrade
    Invoke-SerenaUpgrade
    Invoke-ImpeccableUpgrade
}


function Invoke-SkillsUpgrade {
    if (-not (Get-Command npx -ErrorAction SilentlyContinue)) { Write-Warning "npx not found."; return }
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Updating skills.sh skills..." -ForegroundColor Cyan
    npx --yes skills update -g -y
    if ($LASTEXITCODE -eq 0) { Write-Host "skills.sh skills updated." -ForegroundColor Green }
    else { Write-Warning "skills.sh update failed (exit code $LASTEXITCODE)." }
}

function Invoke-Context7Upgrade {
    if (-not (Get-Command ctx7 -ErrorAction SilentlyContinue)) { Write-Warning "ctx7 not found; skipping Context7."; return }
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Updating Context7 for coding agents..." -ForegroundColor Cyan
    ctx7 setup --cli --opencode --claude --codex --yes
    if ($LASTEXITCODE -eq 0) { Write-Host "Context7 configured for coding agents." -ForegroundColor Green }
    else { Write-Warning "Context7 setup failed (exit code $LASTEXITCODE)." }
}

function Invoke-CavemanUpgrade {
    if (-not (Get-Command npx -ErrorAction SilentlyContinue)) { Write-Warning "npx not found; skipping caveman."; return }
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Updating Caveman for OpenCode, Codex and Claude..." -ForegroundColor Cyan
    $failed = $false
    # Only OpenCode goes through the installer. For Codex it would run `skills add --skill '*'`, which puts all 22 skills in ~/.agents/skills,
    # and the SessionStart hook it adds does nothing while defaultMode is off.
    npx -y github:JuliusBrussee/caveman -- --only opencode --force --non-interactive
    if ($LASTEXITCODE -ne 0) { $failed = $true }
    # Codex and Claude Code take caveman as a plugin.
    if (Get-Command codex -ErrorAction SilentlyContinue) {
        codex plugin marketplace upgrade caveman
        if ($LASTEXITCODE -eq 0) { codex plugin add caveman@caveman }
        if ($LASTEXITCODE -ne 0) { $failed = $true }
    }
    if (Get-Command claude -ErrorAction SilentlyContinue) {
        claude plugin marketplace update caveman
        if ($LASTEXITCODE -eq 0) { claude plugin update caveman@caveman }
        if ($LASTEXITCODE -ne 0) { $failed = $true }
    }
    if (-not $failed) { Write-Host "Caveman updated." -ForegroundColor Green }
    else { Write-Warning "Caveman update failed (exit code $LASTEXITCODE)." }
}

function Invoke-PonytailUpgrade {
    $hasCodex = [bool](Get-Command codex -ErrorAction SilentlyContinue)
    $hasClaude = [bool](Get-Command claude -ErrorAction SilentlyContinue)
    if (-not ($hasCodex -or $hasClaude)) { Write-Warning "codex and claude not found; skipping ponytail."; return }
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Updating Ponytail for Codex and Claude..." -ForegroundColor Cyan
    # OpenCode is not here: its @dietrichgebert/ponytail@latest entry updates itself on startup and every 24 h.
    $failed = $false
    # Refresh the marketplace, then update the plugin so the cached copy follows it.
    if ($hasCodex) {
        codex plugin marketplace upgrade ponytail
        if ($LASTEXITCODE -eq 0) { codex plugin add ponytail@ponytail }
        if ($LASTEXITCODE -ne 0) { $failed = $true }
    }
    if ($hasClaude) {
        claude plugin marketplace update ponytail
        if ($LASTEXITCODE -eq 0) { claude plugin update ponytail@ponytail }
        if ($LASTEXITCODE -ne 0) { $failed = $true }
    }
    if (-not $failed) { Write-Host "ponytail updated." -ForegroundColor Green }
    else { Write-Warning "ponytail update failed (exit code $LASTEXITCODE)." }
}

function Invoke-RtkUpgrade {
    if (-not (Get-Command rtk -ErrorAction SilentlyContinue)) { Write-Warning "rtk not found."; return }
    $hasCodex = [bool](Get-Command codex -ErrorAction SilentlyContinue)
    $hasClaude = [bool](Get-Command claude -ErrorAction SilentlyContinue)
    $hasOpenCode = [bool](Get-Command opencode -ErrorAction SilentlyContinue)
    if (-not ($hasCodex -or $hasClaude -or $hasOpenCode)) { Write-Warning "codex, claude and opencode not found; skipping rtk."; return }
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Updating RTK for Codex, Claude and OpenCode..." -ForegroundColor Cyan
    $failed = $false
    # Refreshes RTK.md and keeps the hook (hooks.json for Codex, settings.json for Claude, plugins/rtk.ts for OpenCode).
    # --opencode also does the Claude setup, so it replaces the plain Claude run.
    if ($hasCodex) { rtk init -g --codex; if ($LASTEXITCODE -ne 0) { $failed = $true } }
    if ($hasOpenCode) { rtk init -g --opencode --auto-patch; if ($LASTEXITCODE -ne 0) { $failed = $true } }
    elseif ($hasClaude) { rtk init -g --auto-patch; if ($LASTEXITCODE -ne 0) { $failed = $true } }
    if (-not $failed) { Write-Host "rtk updated." -ForegroundColor Green }
    else { Write-Warning "rtk update failed (exit code $LASTEXITCODE)." }
}

function Invoke-HeadroomUpgrade {
    if (-not (Get-Command uv -ErrorAction SilentlyContinue)) { Write-Warning "uv not found; skipping headroom."; return }

    # NOTE: do NOT use `headroom update` / plain `uv tool upgrade headroom-ai`.
    # The published wheel metadata omits the ast-grep-cli !=0.44.1 exclusion
    # (headroom issue #2462), so a plain re-resolve pulls the trojaned
    # ast-grep-cli 0.44.1 (Trojan:Win64/Lazy!MTB, headroom issue #2332).
    # --force reinstalls/upgrades headroom-ai to latest while excluding it.
    # Python 3.12 uses xxhash's prebuilt wheel; newer Python versions need MSVC.
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Updating headroom (safe, ast-grep-cli 0.44.1 excluded)..." -ForegroundColor Cyan
    uv tool install "headroom-ai[all]" --with "ast-grep-cli>=0.30.0,!=0.44.0,!=0.44.1" --python 3.12 --force
    if ($LASTEXITCODE -eq 0) { Write-Host "headroom updated." -ForegroundColor Green }
    else { Write-Warning "headroom update failed (exit code $LASTEXITCODE)." }
}

function Invoke-SerenaUpgrade {
    if (-not (Get-Command uv -ErrorAction SilentlyContinue)) { Write-Warning "uv not found; skipping serena."; return }
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Updating serena..." -ForegroundColor Cyan
    uv tool upgrade serena-agent
    if ($LASTEXITCODE -eq 0) { Write-Host "serena updated." -ForegroundColor Green }
    else { Write-Warning "serena update failed (exit code $LASTEXITCODE)." }
}

function Invoke-ImpeccableUpgrade {
    if (-not (Get-Command npx -ErrorAction SilentlyContinue)) { Write-Warning "npx not found; skipping impeccable."; return }
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Updating impeccable..." -ForegroundColor Cyan
    npx impeccable update -y --providers=codex, cursor, opencode, pi --scope=global
    if ($LASTEXITCODE -eq 0) { Write-Host "impeccable updated." -ForegroundColor Green }
    else { Write-Warning "impeccable update failed (exit code $LASTEXITCODE)." }
}

Set-Alias -Name update-serena  -Value Invoke-SerenaUpgrade
Set-Alias -Name upgrade-serena -Value Invoke-SerenaUpgrade
Set-Alias -Name update-context7 -Value Invoke-Context7Upgrade
Set-Alias -Name upgrade-context7 -Value Invoke-Context7Upgrade
Set-Alias -Name update-ctx7  -Value Invoke-Context7Upgrade
Set-Alias -Name upgrade-ctx7 -Value Invoke-Context7Upgrade
Set-Alias -Name update-caveman  -Value Invoke-CavemanUpgrade
Set-Alias -Name upgrade-caveman -Value Invoke-CavemanUpgrade
Set-Alias -Name update-ponytail  -Value Invoke-PonytailUpgrade
Set-Alias -Name upgrade-ponytail -Value Invoke-PonytailUpgrade
Set-Alias -Name update-rtk  -Value Invoke-RtkUpgrade
Set-Alias -Name upgrade-rtk -Value Invoke-RtkUpgrade
Set-Alias -Name update-headroom  -Value Invoke-HeadroomUpgrade
Set-Alias -Name upgrade-headroom -Value Invoke-HeadroomUpgrade
Set-Alias -Name update-skills  -Value Invoke-SkillsUpgrade
Set-Alias -Name upgrade-skills -Value Invoke-SkillsUpgrade
Set-Alias -Name update-harness  -Value Invoke-HarnessUpgrade
Set-Alias -Name upgrade-harness -Value Invoke-HarnessUpgrade
Set-Alias -Name update-impeccable  -Value Invoke-ImpeccableUpgrade
Set-Alias -Name upgrade-impeccable -Value Invoke-ImpeccableUpgrade






