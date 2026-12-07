#!/usr/bin/env bash
# The battery popup (quickshell/BatteryWidget.qml): the last 24 h of charge and
# power draw from UPower, battery health, and the apps using the most CPU
# right now, summed per program (per-app power needs root, e.g. powertop).
set -uo pipefail

bat="$(upower -e | grep -m1 '/battery_')"
[ -n "$bat" ] || { echo '{}'; exit 0; }

history() {
  # a(udu): time, value, state (1 charging, 2 discharging, 4 full).
  busctl --system --json=short call org.freedesktop.UPower "$bat" \
    org.freedesktop.UPower.Device GetHistory suu "$1" 86400 400 2>/dev/null |
    jq -c '[.data[0][] | {t: .[0], v: .[1], s: .[2]}] | sort_by(.t)' || echo '[]'
}

info="$(upower -i "$bat")"
field() { sed -nE "s/^ *$1: *([0-9.]+).*/\1/p" <<<"$info" | head -1; }

# top's second sample: CPU use over the last second, not since each process
# started. Nix wrappers (".firefox-wrapped") and Firefox's tab processes
# ("Isolated Web Co") count as "firefox".
apps="$(top -bn2 -d1 -w512 | awk '/^top -/ {n++} n == 2 && $1 ~ /^[0-9]+$/ {p = $12; sub(/^\./, "", p); sub(/-wra(p(p(e(d)?)?)?)?$/, "", p)
  if (p ~ /^(kworker|ksoftirqd|rcu_)/) next
  if (p ~ /^(Isolated|Web|WebExtensions|Privileged|RDD|Socket|Utility)$/) p = "firefox"
  c[p] += $9}
  END {for (k in c) if (c[k] >= 0.5) printf "%s\t%.1f\n", k, c[k]}' |
  sort -t$'\t' -k2 -nr | head -5 | jq -Rc 'split("\t") | {name: .[0], cpu: (.[1] | tonumber)}' | jq -sc .)"

jq -nc --argjson charge "$(history charge)" --argjson rate "$(history rate)" --argjson apps "$apps" \
  --arg full "$(field energy-full)" --arg design "$(field energy-full-design)" --arg cycles "$(field charge-cycles)" \
  '{charge: $charge, rate: $rate, apps: $apps,
    health: (if ($full != "" and $design != "") then ($full | tonumber) / ($design | tonumber) else null end),
    full: ($full | tonumber? // null), cycles: ($cycles | tonumber? // null)}'
