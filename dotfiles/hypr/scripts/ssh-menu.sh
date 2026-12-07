#!/usr/bin/env bash
# Pick a Linux machine on the tailnet in the bar's menu (quickshell/Menu.qml), SSH into it in kitty.

ONLINE=$'\U000f0318'  # nf-md-lan_connect
OFFLINE=$'\U000f0319' # nf-md-lan_disconnect

notify() { notify-send -a "SSH" "$1" "${2:-}"; }

# Short MagicDNS name (first DNSName label): HostName may contain spaces.
# Retired machines linger on the tailnet: skip any offline for over a week.
hosts="$(tailscale status --json 2>/dev/null | jq -r --arg on "$ONLINE" --arg off "$OFFLINE" '
    (now - 7 * 86400) as $cut
    | [.Peer[]? | select(.OS == "linux")
     | select(.Online or (((.LastSeen // "") | sub("\\.[0-9]+"; "") | fromdateiso8601? // 0) > $cut))
     | {name: (.DNSName | split(".")[0]), online: .Online}]
    | sort_by((.online | not), .name)[]
    | "\(if .online then $on else $off end)  \(.name)"')"

if [ -z "$hosts" ]; then
    notify "No tailnet machines found" "Is tailscale up?"
    exit 1
fi

choice="$(printf '%s\n' "$hosts" | "$HOME/.config/quickshell/scripts/qmenu.sh" -i -p "SSH")"
[ -z "$choice" ] && exit 0

host="${choice##* }"
exec kitty --title "ssh $host" ssh "$host"
