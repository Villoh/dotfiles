# Tiling desktop on Windows (komorebi, whkd, masir, YASB, AltSnap)

Windows is tiled by komorebi, with whkd for the keys, masir for focus-follows-mouse, YASB as the bar, AltSnap for
dragging windows with the Windows key. YASB's Quick Launch is the launcher. It replaces AetherWM (Hyprland-like
manager of Aether); the Aether files are still in the repo until they are cleaned up (see `windows.md`).

## What is installed and where

| App | Package | Config in the repo | Start |
|-----|---------|--------------------|-------|
| komorebi | winget `LGUG2Z.komorebi` | `dot_config/komorebi/komorebi.json` | `startup.json` (folder entry `komorebi`) |
| whkd | winget `LGUG2Z.whkd` | `dot_config/whkdrc`, `dot_config/komorebi/launch.ps1` | started by `komorebic start --whkd` |
| masir | winget `LGUG2Z.masir` | none | started by `komorebic start --masir` |
| YASB | winget `AmN.yasb` | `dot_config/yasb/config.yaml`, `styles.css` | `startup.json` (folder entry `YASB`) |
| AltSnap | winget `AltSnap.AltSnap` | `AppData/Roaming/AltSnap/AltSnap.ini` (module `desktop`) | `startup.json` (registry entry, `-hide`) |

All of them are one module, `desktop` (with Nilesoft; on in `full` and `minimal`): its configs and its `startup.json` entries
(`"module": "desktop"`) are deployed only while it is on. All of them are in `packages/windows/winget/packages.json`
and in `minimal.json`. Config files are symlinks into the repo, so editing them in `~/.config` edits
the source. komorebi is free for personal use only (Komorebi License).

The startup command is:

```
komorebic start --whkd --masir --config %USERPROFILE%\.config\komorebi\komorebi.json
```

`windows-startup` (`run_onchange_after_06`) registers the `startup.json` entries, so a `chezmoi apply` is needed
after changing them.

## komorebi.json

- **Monitors and workspaces** (as in DMS): workspaces 1-5 on the left monitor (DISPLAY2), 6-10 on the right one
  (DISPLAY3). `display_index_preferences` pins each index to a monitor by its device id, so they never swap. Find
  the ids with `komorebic state` (`device_id`). The order of `monitors` is the native order of the monitors, not
  the preferred one: if the workspaces end up on the wrong monitor after changing it, delete
  `%LOCALAPPDATA%\Temp\komorebi.state.json` (komorebi keeps stale state there) and restart.
- **Look:** 4 px gaps, 2 px border. Border colours come from the Vercel Dark palette: `#52a8ff` focused,
  `#00ac3a` stack, `#9440d5` monocle, `#2e2e2e` unfocused.
- **Rules:** Calculator and Task Manager float, Snipping Tool is ignored. `rustyfiles.exe` and `zen.exe` (Zen Browser, a Firefox) need both
  `manage_rules` and `object_name_change_applications`: their windows never send the show event komorebi manages
  on, only name changes. Another app that stays floating may need the same pair. `komorebic visible-windows`
  lists what komorebi manages.
- **Not set:** `focus_follows_mouse` (the `--ffm` flag is retired; masir does it) and the bar (YASB is the bar;
  komorebi writes a sample `komorebi.bar.json` on start, which is git-ignored).
- Check a change with `komorebic check` (set `KOMOREBI_CONFIG_HOME` to the folder). komorebi must be restarted for
  `monitors` changes: `komorebic stop --whkd`, then the start command above.

## whkdrc (the keys)

`.shell cmd` on purpose: pwsh with its profile took 1.5 s per key. Apps go through
`pwsh -NoProfile -File ...\launch.ps1 <Start menu name>`. whkd does **not** reload the file: restart whkd after
editing it (`taskkill /F /IM whkd.exe`, then `komorebic start --whkd` or start `whkd.exe`). A bad line is silently
ignored but can stop every key from loading; keep the file plain ASCII and check it after editing.

| Keys | Action |
|------|--------|
| `Win+Return` / `Win+Alt+Return` | Windows Terminal / with tmux |
| `Win+Shift+<letter>` | Apps by Start menu name (Brave, Mail, Claude, Telegram, ZapFast, Aeri, Bitwarden, Sunbird, Zed...) |
| `Win+E` / `Win+Shift+F` | File Explorer / rustyfiles on the home folder |
| `Win+Q`, `Win+T`, `Win+F`, `Win+Alt+F` | Close, float, monocle, maximize |
| `Win+R`, `Win+Alt+L`, `Win+Alt+Shift+L` | Flip layout, columns layout, BSP layout |
| `Win+arrows` or `Win+h/j/k` | Focus; with `Shift` it moves the window |
| `Win+-` / `Win+=` (`Shift` for height) | Resize |
| `Win+1..9,0` | Go to workspace 1-10 (`focus-monitor-workspace`, so it also changes monitor) |
| `Win+Shift+1..0` / `Win+Shift+Alt+1..0` | Move the window and follow / send it and stay |
| `Win+PageUp/PageDown` | Previous / next workspace on this monitor |
| `Win+Ctrl+Alt+<dir>` | Focus the other monitor; `Win+Shift+Ctrl+<dir>` moves the window there |
| `Win+Shift+Alt+arrows` | Move the workspace to the other monitor |
| `Win+Shift+L` | Lock |

Not carried over from Hyprland: overview, scratchpad and the mouse-wheel binds. `Win+L` is Windows' own lock.
Dragging windows with the Windows key (left button moves, right button resizes) is AltSnap's (`Hotkeys=5B` in
the ini); komorebi re-tiles the window when you let go.

## YASB

`config.yaml` has one bar definition for every screen (`screens: ["*"]`), so each monitor gets its own bar with its own workspaces. The workspaces widget is the komorebi one
(`komorebi.workspaces.WorkspaceWidget`): empty labels, and the CSS (`.komorebi-workspaces .ws-btn`) draws a dot
per workspace and a pill for the active one, like the old Windows desktops widget. YASB reloads the config and
the CSS on save, but not always when the file is a symlink edited through its target: run `yasbc reload` if a change does not show. The wallpaper widget opens its gallery with `Alt+W` and reads
`C:/Users/mikel/Pictures/Wallpapers`: the widget does not expand `%USERPROFILE%`, so the path names the user.
The GitHub token is in `%LOCALAPPDATA%\yasb\github_token`, outside the repo.

## Quick Launch

YASB's `quick_launch` widget opens with `Alt+Space`. Apps show without a prefix; `=` calculator, `?` web search,
`>` system commands, `@` Windows settings, `!` kill process, `:` emoji, `/` files, `cb` clipboard history, `~` units,
`win` window switcher.

Flow Launcher is no longer installed or started. Its `Settings.json` and `Vercel Geist` theme stay tracked in
`AppData/Roaming/FlowLauncher/` in case it comes back.

## Themes (Vercel Dark)

Everything is on the palette of the `Vercel Dark` theme of `dot_config/zed/themes/vercel-theme.json`. Apps that
select a theme by name in a config shared with Linux (yazi, pi, Zellij, Tern, herdr, warp, Meiro,
Yapfast, ZapFast, Sunbird) get a static `shell` theme on Windows (rendered once from the old `aether-theme` templates);
matugen/DMS generates `shell` on Linux, so those files are ignored there in `.chezmoiignore`. The ones with
their own per-OS theme use `vercel-geist` directly (Alacritty, btop, Nilesoft, WezTerm, Windows Terminal, Zed).
Yapfast stores an imported copy of its theme: delete the old `shell` in Appearance and import
`AppData/Local/yapfast-theme/shell.yapfast-theme.json` again after changing it. ZapFast has `Vercel Geist`
(all black) and `Vercel Geist Soft` (lighter panel).
Sunbird (the Discord Phoenix mod) has `AppData/Local/DiscordPhoenix/sunbird/themes/shell.theme.css.tmpl`; pick it in
Settings > Sunbird > Themes. It is a template only so chezmoi writes a real file, since Sunbird ignores a theme that
is a symlink out of its themes folder. Folder not verified on Windows (taken from Sunbird's loader).

Sunbird itself: `mise install` only downloads its launcher (`github:sunbird-tools/sunbird` in `config.windows.toml`).
Install Discord Phoenix by hand (no winget package), run the launcher once (it installs itself to
`%LOCALAPPDATA%\Sunbird` and updates itself), then `startup.json` starts `%LOCALAPPDATA%\Sunbird\sunbird.exe` at login
(skipped until that file exists). Turn off "Start Sunbird on login" in Sunbird, or Windows starts it twice.

## Troubleshooting

- **No keys work:** restart whkd and check `whkdrc` for stray lines (`grep -nvE '^(#|\.shell|$|[a-z_ +0-9]+ : )'`).
- **Focus does not follow the mouse:** masir must be running (`tasklist | findstr masir`); start komorebi with
  `--masir`.
- **Workspaces on the wrong monitor, or duplicated:** delete `komorebi.state.json` in `%LOCALAPPDATA%\Temp` and
  restart komorebi.
- **A window floats when it should tile:** see Rules above.
- **Alt+Space:** YASB owns it. rustyfiles' quick search is off (`quick_search = false`): it starts first and would take the hotkey.
