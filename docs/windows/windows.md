# Windows configuration

## Running PowerShell commands from bash

The shell in this environment is bash (Git Bash / MSYS2). PowerShell cmdlets are not available directly — use `powershell.exe -NoProfile -Command` to invoke them:

```bash
powershell.exe -NoProfile -Command "Get-ChildItem \$env:APPDATA"
```

For multi-line scripts:

```bash
powershell.exe -NoProfile -Command "
  \$src = \"\$env:APPDATA\MyApp\config.json\";
  Copy-Item \$src 'C:\backup\config.json'
"
```

Prefer `curl` for simple downloads — it's available natively in bash and avoids the quoting overhead:

```bash
curl -L "https://example.com/file.zip" -o "$APPDATA/MyApp/file.zip"
```

## AppData tracked configs

| Path in repo | Deployed to | Notes |
|-------------|-------------|-------|
| `AppData/Roaming/alacritty/` | `~/AppData/Roaming/alacritty/` | Terminal config |
| `AppData/Roaming/GHelper/create_config.json` | `~/AppData/Roaming/GHelper/config.json` | Full copy with the Atlas power scheme in every mode (`scheme_0`..`2`), written only if missing (G-Helper replaces the file and stores runtime state in it, so it is not linked). Copy it here again after changing settings |
| `AppData/Roaming/gnupg/` | `~/AppData/Roaming/gnupg/` | GPG config |
| `AppData/Roaming/warp/` | `~/AppData/Roaming/warp/` | Only catppuccin_*.yml and purpulish.yaml themes tracked |
| `AppData/Roaming/ytm-player/` | `~/AppData/Roaming/ytm-player/` | auth.json, history.db, session.json gitignored |
| `AppData/Local/.../WindowsTerminal/settings.json` | `~/AppData/Local/...` | |

## Windows junctions

Apps that don't respect `$HOME` or need a folder-level link are handled via junctions in `.chezmoiscripts/run_onchange_02_windows-junctions.ps1.tmpl` (list in `packages/windows/system/junctions.json`).

| Junction target (live) | Source in chezmoi | App |
|-----------------------|-------------------|-----|
| `~/scoop/persist/btop/btop.conf` | `dot_config/btop/btop.conf` | btop (file symlink) |
| `~/AppData/Roaming/Zed` | `dot_config/zed` | Zed editor |
| `~/AppData/Roaming/yazi/config` | `dot_config/yazi` | Yazi file manager |
| `~/AppData/Roaming/Tern/settings.json`, `.../Tern/plugins` | `dot_config/tern/` | Tern (file symlink + junction: `Tern/themes` is written by Aether and stays out of the repo) |
| `~/AppData/Roaming/Zellij/config`    | `dot_config/zellij`           | Zellij terminal multiplexer      |
| `~/AppData/Roaming/gitui`            | `dot_config/gitui`            | Gitui TUI git client             |
| `~/AppData/Roaming/uv/uv.toml`       | `dot_config/uv/uv.toml`       | uv (file symlink: the folder holds uv's Pythons and tools, which must stay out of the repo) |

All junctions are built using:
```powershell
$source = ("{{ .chezmoi.sourceDir }}").Replace('/', '\')
```
`chezmoi.sourceDir` returns forward slashes on Windows — the `.Replace` is mandatory.

## Documents

| Path | Description |
|------|-------------|
| `Documents/PowerShell/Microsoft.PowerShell_profile.ps1` | Main PS profile; dot-sources `PrettyPowerShell/PrettyPowerShell.ps1` |
| `Documents/PowerShell/PrettyPowerShell/PrettyPowerShell.ps1` | `Profile.ps1` of [Villoh/powershell-profile](https://github.com/Villoh/powershell-profile) v1.1.5, copied into the repo. It starts Starship, zoxide, Terminal-Icons and fastfetch with the configs in `~/.config`. Do not run its `Setup.ps1` (installs with winget, duplicates scoop). To update, copy the new `Profile.ps1` over it |
| `Documents/PowerShell/Modules/` | Terminal-Icons, PowerToys Configure modules |
| `Documents/PowerShell/Functions/bitwarden.ps1` | Bitwarden CLI helpers (sensitive) |
| `Documents/PowerShell/Functions/nordwg.ps1` | `nordwg login\|start\|stop\|status\|logout`: NordLynx with the WireGuard client (`winget install WireGuard.WireGuard`), unsupported by NordVPN. Check: `pwsh -NoProfile -File tests/nordwg.tests.ps1` |
| `Documents/PowerShell/Functions/ovpn.ps1` | `ovpn start\|stop\|status\|list\|import\|delete\|login\|logout` for NordVPN and other providers (`~\OpenVPN\config\<provider>-<server>-<udp\|tcp>.ovpn`); `--backend gui` (OpenVPN GUI, default) or `direct` (elevated `openvpn.exe`). Check: `pwsh -NoProfile -File tests/ovpn.tests.ps1` |
| `Documents/PowerShell/Functions/secrets.ps1` | Manual secret refresh with `fzf`, backed by `packages/windows/system/secrets.json` |
| `Documents/PowerShell/Functions/backup.ps1` | `backup-herdr` saves Windows inventory to `packages/windows/herdr-plugins.json` without commit refs; `backup` includes it |
| `Documents/PowerShell/Functions/restore.ps1` | Reads Windows inventory from `packages/windows/herdr-plugins.json`; `restore -Manager herdr -All -Yes` restores all; use `-Plugin id1,id2` to select. `-Yes` accepts plugin trust prompts |

## Package commands

```powershell
backup -Manager winget,scoop
restore -Manager mise
update -Manager mise,scoop
```

`-Manager` accepts one or more names and skips the restore manager menu, not
package/profile selection. Without parameters, `backup` and `update` process all
supported managers; `restore` opens its existing menu. Duplicate names run once.
`update-all` / `upgrade-all` always update all managers and reject `-Manager`.
Supported per-manager aliases remain available.

Backup managers: `winget`, `scoop`, `herdr`. Restore also supports
`winget-elevated` and `mise`. Update supports `winget`, `scoop`, `mise`.
Herdr's `-Plugin`, `-All`, and `-Yes` require `-Manager herdr` alone.

## mise tools

mise manages the global CLI tools (npm, PyPI, cargo and GitHub release
binaries) that scoop does not ship. Runtimes and coding agents come from scoop:
`nodejs24` (`versions` bucket, the major NixOS uses), `uv`, `bun`, `claude-code`,
`codex`, `opencode`, `oh-my-pi`, `pi-coding-agent`. The `npm:` tools run on that
node and the `pypi:` ones are installed with that uv. npm/bun/pnpm/uv/bin/cargo
global installs are no longer installed, backed up,
restored or updated by these scripts. Their old Windows inventories
(`bin-packages.txt`, `cargo/`) were moved into mise configuration.

Windows reads two chezmoi-managed files:

- `dot_config/mise/config.toml` — the tools both systems share, plus the
  settings. `config.windows.toml` (GitHub release apps, cargo tools) and
  `config.linux.toml` add the platform-specific ones. `miserc.toml.tmpl` selects
  one by OS (`env = ["windows"]`), so mise only loads its own.
- Each file has its own lock: `mise.lock` (shared tools, both platforms),
  `mise.windows.lock` and `mise.linux.lock`. A machine only rewrites the
  shared lock and its own, so Windows and Linux never conflict on the rest.

`pypi:ytm-player` needs `libmpv-2.dll`, which scoop's `mpv` does not ship: take it from an `mpv-dev` archive and
put it in `~/scoop/apps/mpv/current` (or any directory on `PATH`); `ytm doctor` checks it.

Settings in `config.toml` use `locked = true`: after adding a tool run
`mise lock --global` on Windows to record it (on Linux the same, for the
shared lock keep `--platform linux-x64,windows-x64`). Restore with:

```powershell
mise trust --all
mise install
```

`restore -Manager mise` (or the bootstrap script) does exactly that.
`update -Manager mise` (also `update-mise` / `upgrade-mise`) runs
`mise upgrade`, preserving version ranges without `--bump`, then refreshes the
Start Menu and Startup shortcuts. `update-all` / `upgrade-all` includes it. The mise executable itself is managed by Scoop.
The pnpm/uv/npm configuration files stay: they only harden project-level
installs and the `uv` calls mise makes for `pypi:` tools.

## Scripts

| Script | Description |
|--------|-------------|
| `.chezmoiscripts/run_once_00_windows-install.ps1.tmpl` | Bootstrap and interactive winget/scoop/mise install |
| `.chezmoiscripts/run_onchange_01_windows-secrets.ps1.tmpl` | Writes API keys from Bitwarden (needs `enable_secrets`) |
| `.chezmoiscripts/run_onchange_02_windows-junctions.ps1.tmpl` | Creates the junctions in `junctions.json` |
| `.chezmoiscripts/run_onchange_03_windows-nilesoft.ps1.tmpl` | Nilesoft Shell context menu imports |
| `.chezmoiscripts/run_once_after_04_windows-setup.ps1.tmpl` | Starts the `startup.json` apps once |
| `.chezmoiscripts/run_onchange_after_05_windows-mise-integration.ps1.tmpl` | Adds the mise shims to the user `PATH` and creates Start Menu shortcuts for the portable apps (mise, or any `.exe` path) in `packages/windows/system/shortcuts.json` (re-runs when `mise.lock` changes) |
| `.chezmoiscripts/run_after_10_windows-zen-theme.ps1.tmpl` | Links the Zen theme in `other_config/zen/` (static Vercel Geist) into Zen's default profile and enables `userChrome.css` |
| `.chezmoiscripts/run_onchange_after_06_windows-startup.ps1.tmpl` | Registers the entries in `startup.json`, after mise installs the portable apps some of them point to |

## Desktop shell

The tiling desktop in use now (komorebi, whkd, masir, YASB, AltSnap) is documented in
[`tiling.md`](tiling.md). The rest of this section describes Aether and AetherWM, which it replaces and which are
still in the repo until they are cleaned up.

Aether (Caelestia on Quickshell) is the Windows desktop: bar, launcher, dashboard, notifications,
lock screen, wallpaper and colours. AetherWM, its Hyprland-compatible window manager, reads
`~/.config/hypr/hyprland.conf` (`dot_config/hypr/`, Windows only; on Linux NixOS owns Hyprland).
What is tracked of Aether's settings:

| File | In the repo | Why |
|------|-------------|-----|
| `%LOCALAPPDATA%\caelestia\shell.json` | `AppData/Local/caelestia/` (symlink) | The real store: only the options you changed. Settings changed in Aether show up in `git diff` |
| `%LOCALAPPDATA%\caelestia\keybinds.json` | `AppData/Local/caelestia/` (symlink) | Shortcuts changed in Aether |
| `~/.config/caelestia/user/terminals.json` | `dot_config/caelestia/user/` (symlink) | Colour templates (below) |
| `~/.config/caelestia/windows.json` | `create_windows.json.tmpl`: written only if missing | Seed with the choices that differ from the defaults. Aether rewrites the file and it holds the PIN hash, so it is never tracked whole; the setup keeps an existing one. Copy a new choice there by hand |

Not tracked: `~/.config/caelestia/<part>.json` (Aether regenerates them from `shell.json`), the rest of `user/`
(shipped examples), `monitors\` (per machine) and `komorebi`/`hyprland*` in `windows.json` (set by the AetherWM build).

### Full shell or only the window manager

`desktop full|tiling|status` (`~/.config/desktop/desktop.ps1`, module `aether`, parked: never deployed while the tiling desktop is in use):

| Mode | Runs | Config |
|------|------|--------|
| `full` (default) | AetherWM, then Aether's shell | `hyprland.conf` |
| `tiling` | AetherWM alone, with the Windows taskbar and Start menu | `hypr/tiling.conf`: `hyprland.conf` plus lock on `Super+Shift+L` |

- Switching closes one and starts the other; the mode is saved per machine in `%LOCALAPPDATA%\dotfiles-desktop\mode`.
- The logon task `Desktop` starts the saved mode. `run_onchange_after_07_windows-desktop` registers it (module
  `aether`, one UAC prompt) and removes Aether's `Run\Caelestia`; do not turn "Start with Windows"
  back on in Aether's settings. A Startup folder shortcut would run 40 s later, after every `Run` program.
- **Slow shell load:** Defender scans every file the shell opens. Aether's own setup offers to exclude its process
  (`qsw.exe` only; on by default, one UAC prompt), and Aether settings > Performance > "Start-up speed" turns it
  on or off later. It lowers protection a little. `desktop defender-off` still removes the exclusion from a
  terminal, whatever Aether's settings say.
- Both modes need Aether installed with AetherWM. In `tiling` mode there is no wallpaper colouring: apps keep the
  last colours.

### Colours from the wallpaper

Aether computes them with a Python program in `Aether Shell\cli\venv`, which the release does not ship: without it
every scheme command exits 127 and the shell keeps its default palette. `run_onchange_after_08_windows-aether-colours`
creates it with uv (Python 3.13, `pillow`, `materialyoucolor`) and runs again when the pinned Aether version changes.
Colours follow the wallpaper only with the `dynamic` scheme: `caelestia scheme set -n dynamic` (or `>scheme` in the
launcher); `caelestia` creates its state with a fixed scheme.

Aether themes other apps itself from `~/.config/caelestia/user/terminals.json`, every time the
wallpaper, the mode or that file changes. Its built-in Alacritty and Windows Terminal writers are off
(`"alacritty": false`, `"windowsTerminal": false`): they write into `alacritty.toml` and `settings.json`,
which are tracked here, and the Windows Terminal one re-serialises the whole file (comments lost).
Its `templates` fill `dot_config/aether-theme/templates/*.in` instead and write the result outside the repo:

| Template | Output | Read by |
|----------|--------|---------|
| `alacritty.toml.in` | `%LOCALAPPDATA%\aether-theme\alacritty.toml` | Alacritty `general.import`, after the static Vercel Geist file |
| `wezterm.toml.in` | `%LOCALAPPDATA%\aether-theme\wezterm.toml` | `wezterm.lua` loads it over its own theme and reloads when it changes |
| `btop.theme.in` | `%LOCALAPPDATA%\aether-theme\btop.theme` | btop `color_theme` |
| `windows-terminal.json.in` | `%LOCALAPPDATA%\Microsoft\Windows Terminal\Fragments\Aether\aether.json` | Windows Terminal: a fragment with the scheme `Aether`, the default `colorScheme`. The terminal does not watch fragments: the mod `mods/WindowsTerminal.qml` runs `aether-theme/Reload-Terminal.ps1` to make it reload |
| `yazi-flavor.toml.in`, `yazi-tmtheme.xml.in` | `%APPDATA%\yazi\config\flavors\shell.yazi\` | Yazi flavor `shell` (`theme.toml`, shared with Linux). The folder is the yazi junction, so it is in `.gitignore` and `.chezmoiignore` |
| `pi.json.in` | `~\.pi\agent\themes\shell.json` | pi theme `shell` (`settings.json`, shared with Linux) |
| `zellij.kdl.in` | `%APPDATA%\Zellij\config\themes\shell.kdl` | Zellij theme `shell` (`config.kdl`, shared with Linux). `themes\` is not a junction, so the file stays out of the repo |
| `sheprd.conf.in` | `%APPDATA%\herdr\themes\shell` | Sheprd theme `shell`, pinned (with the fonts) by `AppData/Roaming/herdr/modify_config-gpui.local.toml`, a modify-template that includes `.chezmoitemplates/sheprd-gpui-local.toml`, the same one `dot_config/herdr` uses on Linux (the app keeps the other keys). Path not verified on a Windows machine |
| `herdr-app.json.in` | `~\.config\herdr-app\themes\shell.json` | herdr-app theme `shell`; nothing selects it (pick it in the app). Path not verified. Not in the repo: the static Vercel Geist theme is `dot_config/herdr-app/themes/vercel-geist.json` |
| `warp.yaml.in` | `%APPDATA%\warp\Warp\data\themes\shell.yaml` | Warp theme `Shell`; pick it in Warp's theme picker |
| `tern.css.in` | `%APPDATA%\Tern\themes\shell.css` | Tern theme `shell` (`settings.json`, shared with Linux; dark only) |
| `meiro.json.in` | `%APPDATA%\Meiro\colors.json` | Meiro (reloads live; light and dark get the same colours) |
| `zed.json.in` | `%APPDATA%\Zed\themes\Aether.json` | Zed theme `Aether`, picked by the `windows` block of `settings.json` (`linux` keeps DankShell). Ignored by git and chezmoi: the folder is the Zed junction |
| `nilesoft.nss.in` | `%LOCALAPPDATA%\aether-theme\nilesoft.nss` | Nilesoft Shell: `imports\theme.nss` (in Program Files) imports it; the deploy script seeds it with Vercel Geist |
| `zapfast.json.in` | `%APPDATA%\paolino\zapfast\config\themes\shell.json` | ZapFast: `AppData/Roaming/paolino/zapfast/config/modify_settings.json` selects it on every apply (only that key). ZapFast does not watch it on Windows: the mod `mods/ZapFast.qml` runs `zapfast reload-themes` |
| `yapfast.json.in` | `%LOCALAPPDATA%\aether-theme\yapfast\theme.json` | Yapfast nightly, started with `--theme-dev <folder>` (Start Menu and startup shortcuts): reloads live. Started without it (a `discord://` link with Yapfast closed) it shows the theme chosen in Settings; `Ctrl+Shift+T` turns this one off until the next start. A palette under 4.5:1 text contrast is rejected and the look before stays; danger colours are Yapfast's own |
| `serein.json.in`, `serein-active.in` | `%LOCALAPPDATA%\serein\extensions\themes\shell\package.json`, `...\themes\active.json` | Serein theme `shell`, selected again on every colour change. Serein reads it only at startup (and on an account switch): no live reload, the colours show after quitting and reopening it. `active.json` must stay without a trailing newline |

AetherWM's window borders have no template (templates only give `#rrggbb`, a comment in `hyprland.conf`): the mod
`mods/HyprlandColours.qml` writes `%LOCALAPPDATA%\aether-theme\hyprland.conf` (focused `primary`, the rest
`outlineVariant`), which `hyprland.conf` sources, and applies it with `hyprctl keyword`.
Zen is themed by Aether itself (`"zen": true`: `chrome/aether-colours.css` in the default profile; restart Zen).
herdr needs nothing: its theme is `terminal`, the terminal's palette.
The Windows Terminal tab row is not part of the fragment (fragments cannot carry UI themes): the `Aether`
theme in `settings.json` sets it to `terminalBackground`, so it follows the active scheme.

The Yazi, pi, Meiro, ZapFast, Yapfast and Serein templates are ports of `dot_config/matugen/dms/templates/` (Linux). Aether has
only the current palette, so `.light`/`.dark` variants become the current colour, `is_dark_mode` blocks keep the
dark branch, and matugen filters (`lighten`, `set_alpha`...) became the nearest Material tone. A change to a
Linux template has to be ported by hand.

- A `{{ name }}` placeholder is a scheme colour (`primary`, `onSurface`, `surfaceContainerHigh`,
  `term0`..`term15`) or a terminal colour (`foreground`, `background`, `cursor`, `red`, `brightBlue`...),
  which follows the overrides in `terminals.json` (`colours`, `templatesColours`). An unknown name is left as is.
- No fallback: until Aether writes, Alacritty shows Vercel Geist, btop its default theme and Windows
  Terminal its default scheme. Nilesoft is the exception: its file is seeded with Vercel Geist.
- A new app: add `templates/<file>.in` and an entry to `templates` in `terminals.json`, and point the app
  at an output outside the repo. Starship and fastfetch need the whole file generated.
- Other shells: `scheme.json` is Caelestia's, so it matches Caelestia, end4 and DMS. noctalia and serp
  colour themselves.

### Keys

`hyprland.conf` mirrors the Linux keys (`nixos-config`: `modules/home/desktop/hyprland`) where AetherWM has
the dispatcher; its header lists what differs and why. Three things to know:

- Aether's shell (Caelestia) keeps 14 keys of its own (launcher, dashboard, lock on `Super+Shift+L`, wallpaper
  picker on `Super+W`...). The `.conf` does not reuse them. Disabling one in Settings > Shortcuts is a manual,
  per-machine step, so the repo avoids the conflict instead. `keybinds.json` is not tracked: the shell
  rewrites it with the binds it reads from the `.conf`.
- The apps (`Super+Shift+B/F/E/M/C/Q/T/A/G/Z/Y/V/D`, and `Super+Alt+Shift+M` for MailCraft) open through `dot_config/hypr/launch.ps1`, by the
  name the app has in the Start Menu, which covers winget, MSIX and the mise shortcuts alike.
- Windows keeps `Win+Shift+S` (screenshot), `Print` and `Win+L` (lock).

#### PowerToys

PowerToys (`Microsoft.PowerToys`, in the winget list) registers its own global keys. Three of its defaults are
Linux keys of the apps plane, so they are changed in PowerToys, not here (Settings > the module > Activation
shortcut):

| Module | PowerToys default | Set it to |
|--------|-------------------|-----------|
| Color Picker | `Win+Shift+C` | `Win+Ctrl+Shift+C` |
| Text Extractor | `Win+Shift+T` | `Win+Ctrl+Shift+X` |
| Advanced Paste | `Win+Shift+V` | `Win+Ctrl+Shift+P` |

Do not use `Ctrl+Alt` combinations: with AltGr (US-international or Spanish layouts) it counts as `Ctrl+Alt`.
These three are free in `hyprland.conf`, in Microsoft's list of Windows shortcuts and among the other PowerToys
defaults. It is a manual step: PowerToys rewrites its own `settings.json` (`win`/`ctrl`/`alt`/`shift`/`code`), so
the repo does not track it. FancyZones is better off, AetherWM does the tiling.

## Other Windows configs

- `dot_config/ohmyposh/` — Oh My Posh prompt theme
- `dot_config/wezterm/wezterm.lua` — WezTerm terminal
- `dot_tmux.conf.tmpl` — psmux native tmux-compatible config (`~/.tmux.conf`)
- `program_files/nilesoft/` — Nilesoft Shell (portable)
- `packages/windows/` — Package lists, startup/junction lists and the pinned Aether release
