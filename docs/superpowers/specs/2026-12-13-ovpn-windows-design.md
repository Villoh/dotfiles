# ovpn for Windows: design

## Intent

Use `ovpn` on Windows like on Linux: pick a NordVPN server, connect and disconnect from the
terminal. `dot_local/bin/ovpn` depends on NetworkManager, so Windows gets its own PowerShell
version. The Linux script does not change.

## Approaches

1. OpenVPN GUI (`openvpn-gui --command`): no elevation, the GUI asks for and stores the
   credentials, tray icon. Little code, coarse status.
2. `openvpn.exe` directly: more control, needs elevation and own process handling.

Picked: both, selected with `--backend gui|direct` (or `$env:OVPN_BACKEND`). Default: `gui`.

## Scope

`Documents/PowerShell/Functions/ovpn.ps1`, one `ovpn` function (the profile already loads it).

    ovpn start [server [udp|tcp]] [--limit N]
    ovpn stop
    ovpn status
    ovpn list

- NordVPN only. `start` without a server picks protocol, country, city and server with `fzf`,
  using the NordVPN API; `--limit` (default 20) caps the server list. Default protocol with a
  server: `tcp`, as on Linux.
- Profiles are downloaded on demand to `~\OpenVPN\config` as `nordvpn-<server>-<protocol>.ovpn`.
- One VPN at a time across both backends: `start` disconnects the current one first, and
  `stop` and `status` cover both, so `--backend` only matters for `start`.
- `list` prints the downloaded profiles and marks the active one.

### gui backend

- `openvpn-gui.exe --command connect|disconnect_all`.
- `status` reads the GUI log of each profile in `~\OpenVPN\log`.

### direct backend

- `openvpn.exe` in its own elevated window (one UAC prompt), which shows the log and asks for
  the service username and password. Nothing is stored (my call).
- A state file in `%LOCALAPPDATA%\ovpn` keeps PID, profile and exit event. `stop` signals that
  event elevated, so OpenVPN shuts down cleanly and restores DNS.
- `status` reports the process, not the tunnel, like the Linux `systemd` backend.

`ovpn import` (added after the first version) downloads profiles without connecting, with the
options of the Linux command.

`ovpn login` / `logout` (added later) keep the service credentials in plain text in
`~\OpenVPN\credentials`, restricted to the user, for both backends.

Other providers (added later): the user copies `<provider>-<server>-<udp|tcp>.ovpn` into
`~\OpenVPN\config`; `start`, `login` and `logout` take the provider (default `nordvpn`), with one
credentials file each.

## Out of scope

`creds`, `servers`, `--auth`, kill switch.

## Check

A small self-check for server name validation, and a real connect and disconnect with each
backend (needs your NordVPN service credentials). Add `ovpn` to `docs/windows/windows.md`.
