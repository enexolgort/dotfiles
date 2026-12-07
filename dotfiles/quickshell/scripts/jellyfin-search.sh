#!/usr/bin/env bash
# Jellyfin titles matching $1, for the search panel (quickshell/Search.qml).
# Same config as jellyfin-shelf.sh; prints [] without it.
set -uo pipefail

CONF="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/jellyfin.json"
[ -r "$CONF" ] && [ -n "${1:-}" ] || { echo '[]'; exit 0; }
url="$(jq -r '.url // "http://mnemosyne:8096"' "$CONF")"
key="$(jq -r '.apiKey // empty' "$CONF")"
[ -n "$key" ] || { echo '[]'; exit 0; }

server="$(curl -fsS -m 3 "$url/System/Info/Public" 2>/dev/null | jq -r '.Id // empty')"
curl -fsS -m 4 -G -H "Authorization: MediaBrowser Token=\"$key\"" "$url/Items" \
  --data-urlencode "searchTerm=$1" \
  --data "Recursive=true&Limit=6&IncludeItemTypes=Movie,Series,Episode&Fields=ProductionYear" 2>/dev/null |
  jq -c --arg url "$url" --arg key "$key" --arg server "$server" '[.Items[]? | {
    title: (if .Type == "Episode" then "\(.SeriesName) · \(.Name)" else .Name end),
    sub: ((.Type | ascii_downcase) + (if .ProductionYear then ", \(.ProductionYear)" else "" end)),
    image: (if .ImageTags.Primary then "\($url)/Items/\(.Id)/Images/Primary?fillHeight=96&api_key=\($key)" else "" end),
    link: "\($url)/web/#/details?id=\(.Id)&serverId=\($server)"}]' 2>/dev/null || echo '[]'
