# ovpn for Windows Implementation Plan

**Goal:** `ovpn start|stop|status|list` in PowerShell for NordVPN, with `gui` and `direct` backends.

**Spec:** `docs/superpowers/specs/2026-12-13-ovpn-windows-design.md`

## Task 1: parser and self-check

- `Documents/PowerShell/Functions/ovpn.ps1`: `Get-OvpnOptions([string[]])` returning
  `Command, Server, Protocol, Limit, Backend`, throwing on invalid input.
- `tests/ovpn.tests.ps1` (first, must fail), `tests/**` in `.chezmoiignore`.

## Task 2: commands and backends

- Same file: profile download, `fzf` picker, active detection, `start`, `stop`, `status`, `list`.
- gui: `openvpn-gui --command connect|disconnect <name>` (per name, so foreign profiles stay up).
- direct: elevated `cmd /c openvpn ... --service <event> 0 || pause`; `stop` signals the event, so
  OpenVPN shuts down cleanly and restores DNS. State file holds the `cmd` PID.

## Task 3: docs and deploy

- `docs/windows/windows.md`, `chezmoi apply` of the new file.

## Review Focus

- UAC cancelled on `direct` start or stop: clear error, state not lost.
- Wrong password: the window stays open with the error, `status` shows disconnected.
- NordVPN API or CDN down: clear error, no half-written profile.
- Stale state file after a reboot: ignored, even if the PID was reused.
- `stop` with nothing connected: says so.
