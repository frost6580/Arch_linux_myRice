#!/bin/sh

# One quick look at Wi-Fi, Ethernet and Bluetooth for the bar's status pill
# (services/StatusIconsService.qml). Prints key=value lines; a tool that is
# missing (or has no adapter) just leaves its value empty.
#
#   wifi    "enabled" / "disabled"    the Wi-Fi radio (empty: no NetworkManager)
#   ssid    the Wi-Fi connection that is up, "" when none
#   eth     the wired connection that is up, "" when none
#   vpn     the VPN / WireGuard tunnel that is up, "" when none
#   vpnloc  where Mullvad says the tunnel comes out ("Japan, Osaka"), "" otherwise
#   bt      "yes" / "no"              the Bluetooth adapter's power (empty: no adapter)
#   btdev   the first connected Bluetooth device, "" when none
#
# Nothing here scans: `nmcli dev` only reads NetworkManager's state, so it is
# cheap to run every few seconds.
#
# This runs on a timer for the whole life of the shell, so it spawns as few
# processes as it can: one nmcli per question, one bluetoothctl per question,
# and the picking of the first matching line is done with the shell's own
# builtins (it used to be a sed | head pipeline per value, ~10 extra forks).

w=$(timeout 2 nmcli -t radio wifi 2>/dev/null)
dev=$(timeout 2 nmcli -t -e no -f TYPE,STATE,CONNECTION dev 2>/dev/null)

s=; e=; b=; d=; v=; vl=
sf=0; ef=0; vf=0

# First connected Wi-Fi, Ethernet and VPN/WireGuard/tun device. The state may be
# "connected" or "connected (externally)" (Mullvad brings its tunnel up itself),
# so the name is whatever follows the last colon.
while IFS= read -r line; do
    case $line in
        wifi:connected*)
            if [ "$sf" = 0 ]; then s=${line##*:}; sf=1; fi ;;
        ethernet:connected*)
            if [ "$ef" = 0 ]; then e=${line##*:}; ef=1; fi ;;
        wireguard:connected*|vpn:connected*|tun:connected*)
            if [ "$vf" = 0 ]; then v=${line##*:}; vf=1; fi ;;
    esac
done <<EOT
$dev
EOT

# Bluetooth is not looked at (not used here): bt and btdev stay empty,
# so the bar leaves its icon out.

# Mullvad knows the exit location; only asked while a tunnel is up.
if [ -n "$v" ] && command -v mullvad >/dev/null 2>&1; then
    ms=$(timeout 2 mullvad status 2>/dev/null)
    case $ms in
        Connected*)
            while IFS= read -r line; do
                t=${line#"${line%%[![:space:]]*}"}
                case $t in
                    "Visible location:"*)
                        vl=${t#"Visible location:"}
                        vl=${vl#"${vl%%[![:space:]]*}"}
                        vl=${vl%%. IPv*}
                        break ;;
                esac
            done <<EOT
$ms
EOT
            case $v in wg*-mullvad|*mullvad*) v="Mullvad" ;; esac ;;
    esac
fi

printf 'wifi=%s\nssid=%s\neth=%s\nvpn=%s\nvpnloc=%s\nbt=%s\nbtdev=%s\n' "$w" "$s" "$e" "$v" "$vl" "$b" "$d"
