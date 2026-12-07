#!/usr/bin/env bash
# Link latency for the constellation (quickshell/Fleet.qml): one tailscale ping
# per host given, in parallel. ms is null when it doesn't answer; via is
# "direct" or the DERP relay's name.
set -uo pipefail

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for h in "$@"; do
  (timeout 5 tailscale ping -c 1 --timeout 3s "$h" 2>/dev/null >"$tmp/$h") &
done
wait
for h in "$@"; do
  # "pong from athena (100.x) via 1.2.3.4:41641 in 4ms" or "... via DERP(fra) in 40ms"
  line="$(grep -m1 '^pong' "$tmp/$h")"
  ms="$(sed -nE 's/.* in ([0-9.]+)ms.*/\1/p' <<<"$line")"
  via="$(sed -nE 's/.* via DERP\(([^)]*)\).*/\1/p' <<<"$line")"
  jq -nc --arg n "$h" --arg ms "$ms" --arg via "${via:-direct}" '{($n): {ms: ($ms | tonumber? // null), via: $via}}'
done | jq -sc 'add // {}'
