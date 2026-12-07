#!/usr/bin/env bash
# Live activity for the constellation (quickshell/Fleet.qml): models loaded in
# Ollama, Jellyfin streams, Transmission downloads, the last backup. Each part
# names its host, taken from its URL; a part that doesn't answer is null.
set -uo pipefail

OLLAMA_URL="${OLLAMA_URL:-http://athena:11434}"
TRANSMISSION_URL="${TRANSMISSION_URL:-http://hermes:9091}"
BACKUP_URL="${BACKUP_URL:-http://mnemosyne:3005/api/status}"
JELLYFIN_CONF="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/jellyfin.json"

host() { sed -E 's|^[a-z]+://([^:/]+).*|\1|' <<<"$1"; }
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Ollama: expires_at moves forward each time a model answers.
curl -fsS -m 4 "$OLLAMA_URL/api/ps" 2>/dev/null |
  jq -c --arg h "$(host "$OLLAMA_URL")" '{host: $h, models: [.models[]? | {name, vram: .size_vram}],
    used: ([.models[]?.expires_at] | max)}' >"$tmp/ollama" &

# Jellyfin: sessions playing something in the last minute.
if [ -r "$JELLYFIN_CONF" ]; then
  (
    url="$(jq -r '.url // "http://mnemosyne:8096"' "$JELLYFIN_CONF")"
    key="$(jq -r '.apiKey // empty' "$JELLYFIN_CONF")"
    [ -n "$key" ] || exit 0
    curl -fsS -m 5 -H "Authorization: MediaBrowser Token=\"$key\"" "$url/Sessions?activeWithinSeconds=60" 2>/dev/null |
      jq -c --arg h "$(host "$url")" '{host: $h, sessions: [.[] | select(.NowPlayingItem) | {
        user: .UserName, device: .DeviceName, paused: (.PlayState.IsPaused // false),
        title: (.NowPlayingItem | (.SeriesName // .Name))}]}' >"$tmp/jellyfin"
  ) &
fi

# Transmission: RPC wants the session id it hands out on a 409 first.
(
  rpc="$TRANSMISSION_URL/transmission/rpc"
  sid="$(curl -sS -m 4 -o /dev/null -D - "$rpc" 2>/dev/null | tr -d '\r' | sed -n 's/^X-Transmission-Session-Id: //Ip')"
  [ -n "$sid" ] || exit 0
  curl -fsS -m 5 -H "X-Transmission-Session-Id: $sid" -d '{"method":"torrent-get","arguments":{"fields":["name","status","rateDownload","percentDone"]}}' "$rpc" 2>/dev/null |
    jq -c --arg h "$(host "$TRANSMISSION_URL")" '.arguments.torrents as $t | {host: $h,
      active: ([$t[] | select(.status == 4)] | length), rate: ([$t[].rateDownload] | add // 0),
      done: [$t[] | select(.percentDone >= 1) | .name]}' >"$tmp/transmission"
) &

curl -fsS -m 6 "$BACKUP_URL" 2>/dev/null |
  jq -c --arg h "$(host "$BACKUP_URL")" '{host: $h, last: .lastSnapshot.time}' >"$tmp/backup" &
wait

part() { if [ -s "$tmp/$1" ]; then cat "$tmp/$1"; else echo null; fi; }
jq -nc --argjson o "$(part ollama)" --argjson j "$(part jellyfin)" --argjson t "$(part transmission)" --argjson b "$(part backup)" \
  '{ollama: $o, jellyfin: $j, transmission: $t, backup: $b}'
