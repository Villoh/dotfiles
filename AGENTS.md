# AGENTS.md

## What is this repo

Dual-platform dotfiles managed with [chezmoi](https://chezmoi.io):

- **Windows** — AtlasOS (Win11): AppData, Documents, PowerShell, Scoop, program_files
- **Linux** — NixOS + Hyprland + Dank Material Shell (DMS): personal dot_config, dot_local/bin, and shell configs

## NixOS and chezmoi boundary

NixOS/Home Manager is the source of truth for the operating system, packages,
services, Hyprland/DMS, hardware, and any configuration already declared in the
NixOS repository. Chezmoi manages personal dotfiles, templates, and scripts
that are not managed by Nix. Do not make both systems manage the same file.

Linux files in this repository are not an Arch/CachyOS installer. Package
installation belongs in NixOS/Home Manager; do not add pacman, AUR, or
imperative package-bootstrap logic here. The one exception is the installer's
own prerequisites (Git, GnuPG, chezmoi) on non-NixOS systems, in
`install.sh` and `installer/prereqs.go`: chezmoi's pinned static build into
`~/.local/bin`, git and gnupg with the distribution's package manager (brew on
atomic images). On NixOS they install nothing and point to Home Manager. The GUI's System page
(`installer/nixos.go`) only clones the user's own NixOS configuration and runs
`nixos-rebuild test`/`switch` on it; it never edits that configuration.

## chezmoi essentials

**Mode: symlink.** Source files are symlinked into `$HOME`. Editing a file in `~/.config/` edits the chezmoi source directly — no `chezmoi re-add` needed.

**Platform branching** is done in `.chezmoiignore` with Go templates:

```
{{ if eq .chezmoi.os "windows" }}   # ignored on Linux
{{ if ne .chezmoi.os "windows" }}   # ignored on Windows (covers Linux + macOS)
```

**Always use `chezmoi source-path`** instead of hardcoded `~/.local/share/chezmoi` in scripts.

**Secrets** are GPG-encrypted. Never store plaintext secrets. gitleaks pre-commit hook runs on every commit.

**Submodules** are used for external theme repos. Clone with `--recurse-submodules`.

## Code style

- All comments in code and config files must be written in English

## Key instructions

- When adding a new config file, check if it needs a platform guard in `.chezmoiignore`. Repo metadata files (docs, scripts, package lists, reference configs) must also be listed there so chezmoi never deploys them to `$HOME`
- Windows apps that can't use chezmoi symlinks directly get a **junction** via `.chezmoiscripts/run_onchange_02_windows-junctions.ps1.tmpl` — junctions always point to the chezmoi source dir, never to `~/.config/` as intermediary
- When purging large files from git history, use `git filter-repo` (installed via scoop). Python at `~/AppData/Local/Programs/Python/Python314/python.exe` — the `python` command redirects to the Microsoft Store on Windows
- After `filter-repo`, the `origin` remote is removed and must be re-added manually
- For global CLI tools (Python, npm, cargo, GitHub binaries), add them to the mise config (`dot_config/mise/config.toml`, or `config.windows.toml` / `config.linux.toml` for one platform) instead of using uv/npm/bun/pnpm/cargo/bin directly (not pip). Never install a tool with both mise and scoop: when the Windows scoop list already has it, the mise entry goes in `config.linux.toml`
- `.tmp` files in AppData dirs are created by apps when they can't write to a broken symlink — fix by removing the broken symlink and renaming the `.tmp`

## Reference docs

Load these only when the task is relevant to them:

| File | When to read |
| ------ | ------------- |
| `docs/repo/structure.md` | Exploring the repo, adding new configs, understanding what's tracked |
| `docs/windows/windows.md` | Any Windows-specific config, junctions, AppData, scripts, running PowerShell from bash |
| `docs/windows/tiling.md` | The Windows tiling desktop: komorebi, whkd keys, masir, YASB, AltSnap, Flow Launcher, the Vercel Dark themes |
| `docs/linux/linux.md` | Any Linux/Hyprland config, dot_config, dot_local/bin |
| `docs/repo/commits.md` | Writing or reviewing commit messages |
| `docs/install/bootstrap.md` | Common GPG/SSH/Git/chezmoi handoff after installing an operating system |
| `docs/install/windows-atlas.md` | Windows 11 + AtlasOS installation (Atlas Manager, pinned download, choices) before the common bootstrap |
| `docs/install/omarchy.md` | Omarchy installation, Secure Boot, dual-boot, and post-install integration |
| `docs/install/nixos-dms.md` | NixOS + Dank Material Shell installation, Hyprland vs Niri, and dual-boot |
