#!/usr/bin/env bash
# Self-check for dot_local/bin/ovpn with a fake nmcli: bash tests/ovpn.tests.sh
set -euo pipefail
script="$(cd "$(dirname "$0")/.." && pwd)/dot_local/bin/ovpn"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" XDG_CACHE_HOME="$work/cache" LOG="$work/nmcli.log"
unset OVPN_AUTH OVPN_BACKEND

mkdir -p "$work/bin" "$HOME/.config/openvpn/nordvpn/ovpn_tcp" "$HOME/.config/openvpn/acme/udp"
echo client >"$HOME/.config/openvpn/nordvpn/ovpn_tcp/es1.nordvpn.com.tcp.ovpn"
echo client >"$HOME/.config/openvpn/acme/udp/hq.ovpn"
cat >"$work/bin/nmcli" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$LOG"
case "$*" in
*'NAME,TYPE connection show'*) printf 'acme-hq-udp:vpn\nother-x-udp:vpn\n' ;;
*'-g vpn.data'*) echo 'username = someone' ;;
esac
FAKE
# Git Bash on Windows cannot express mode 600.
printf '#!/usr/bin/env bash\necho 600\n' >"$work/bin/stat"
chmod +x "$work/bin/nmcli" "$work/bin/stat"
export PATH="$work/bin:$PATH"

ovpn() { bash "$script" "$@"; }
fail() {
  echo "FAIL: $*" >&2
  exit 1
}
logged() { grep -qF -- "$1" "$LOG" || fail "nmcli did not run: $1"; }

# Without stored credentials the server defaults to NordVPN and asks through NetworkManager.
ovpn start es1 >/dev/null
logged 'connection up id nordvpn-es1-tcp'
! grep -q passwd-file "$LOG" || fail 'used a password file without login'

# login per provider, in both forms.
printf 'user1\npass1\n' | ovpn login --stdin >/dev/null
printf 'user2\npass2\n' | ovpn login acme --stdin >/dev/null
printf 'user3\npass3\n' | ovpn login --provider vpnd --stdin >/dev/null
grep -qx 'username=user1' "$XDG_CONFIG_HOME/ovpn/credentials" || fail 'nordvpn credentials'
grep -qx 'username=user2' "$XDG_CONFIG_HOME/ovpn/credentials-acme" || fail 'acme credentials'
grep -qx 'username=user3' "$XDG_CONFIG_HOME/ovpn/credentials-vpnd" || fail 'vpnd credentials'
ovpn login acme --check || fail 'login --check'

# Stored credentials are used without --auth file; --auth dms ignores them.
: >"$LOG"
ovpn start hq udp acme >/dev/null
logged 'connection modify id acme-hq-udp +vpn.data username=user2'
logged 'passwd-file'
: >"$LOG"
ovpn --auth dms start hq udp --provider acme >/dev/null
! grep -q passwd-file "$LOG" || fail '--auth dms used the password file'

# Only profiles of known providers are ours.
[[ $(ovpn list | cut -f1) == acme-hq-udp ]] || fail 'list'

ovpn logout acme >/dev/null
[[ ! -e $XDG_CONFIG_HOME/ovpn/credentials-acme ]] || fail 'logout'
! ovpn login acme --check || fail 'login --check after logout'

# start takes the names that list prints.
: >"$LOG"
ovpn --auth dms start nordvpn-es1-tcp >/dev/null
logged 'connection up id nordvpn-es1-tcp'

[[ $(ovpn import --help) == Usage:* ]] || fail 'import --help'

for bad in 'login ../x' 'login my-vpn' 'logout ../x' 'start es1 tcp ../x' 'start ../x udp acme'; do
  # shellcheck disable=SC2086
  if ovpn $bad </dev/null >/dev/null 2>&1; then fail "accepted: $bad"; fi
done

echo 'ovpn: ok'
