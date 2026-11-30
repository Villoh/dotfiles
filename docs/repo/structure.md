# Repository structure

```
chezmoi/
├── .chezmoi.toml.tmpl          # Chezmoi config: mode=symlink, GPG recipient, OS vars
├── .chezmoiignore              # Platform-conditional ignore rules
├── .chezmoiscripts/            # Scripts run by chezmoi on install/change
├── .chezmoitemplates/          # Shared template partials
│
├── dot_config/                 # → ~/.config/
├── dot_local/bin/              # → ~/.local/bin/ (Linux scripts)
├── dot_zprofile, dot_profile   # Shell configs (Linux)
│
├── AppData/                    # → ~/AppData/ (Windows)
├── Documents/                  # → ~/Documents/ (Windows)
├── scoop/                      # → ~/scoop/ (Windows, Scoop package manager)
├── program_files/              # Portable Windows programs (Nilesoft) — not deployed
│
├── packages/                   # Package lists — reference only, not deployed
│   ├── linux/                  # Linux package lists and Herdr plugin inventory
│   └── windows/                # Windows package lists, Herdr inventory, startup/junction lists, pinned Aether release
│
├── other_config/               # Reference configs not deployed by chezmoi
│   ├── system/                 # pacman, sdboot configs (reference)
│   ├── claude/                 # Claude AI config docs
│   └── linux-cachyos-pollrate.toml
│
├── docs/                       # Context docs for Claude
├── installer/                  # Installer GUI for Windows and Linux (Go + MyGo, Material 3), its Nix package and AppImage packaging — not deployed
├── install.ps1, install.sh     # One-shot CLI bootstraps (`irm … | iex`, `curl … | bash`) — not deployed
├── install-gui.ps1, install-gui.sh # Download (or build, on NixOS) and start the installer GUI — not deployed
├── flake.nix, flake.lock       # Builds the installer GUI for Linux (`nix run github:Villoh/dotfiles`) — not deployed
├── .github/assets/             # README screenshots and logos
├── .github/workflows/          # installer-ci.yml (test + build), installer-release.yml (tag → release)
├── .gitleaks.toml              # Gitleaks config (allowlists Windows Terminal and Stylus)
├── .pre-commit-config.yaml     # Pre-commit: gitleaks on every commit
├── README.md
└── LICENSE
```

