#!/usr/bin/env bash
# Load, memory, disks and temperature per host for the constellation
# (quickshell/Fleet.qml), from each host's node-exporter (metricsEnable,
# nixOS/common/metrics.nix), in parallel. Hosts without one are left out.
# CPU comes as cumulative idle/total seconds: Fleet.qml diffs two samples.
set -uo pipefail
port="${FLEET_METRICS_PORT:-9100}"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for h in "$@"; do
  (curl -sf -m 3 "http://$h:$port/metrics" >"$tmp/$h") &
done
wait
for h in "$@"; do
  [ -s "$tmp/$h" ] || continue
  awk -v host="$h" '
    function label(s, k,   r) { r = s; if (!match(r, k "=\"[^\"]*\"")) return ""; r = substr(r, RSTART + length(k) + 2, RLENGTH - length(k) - 3); return r }
    /^#/ { next }
    /^node_cpu_seconds_total\{/ { total += $NF; if (label($0, "mode") == "idle") { idle += $NF; cpus++ } }
    /^node_load1 / { load = $2 }
    /^node_memory_MemTotal_bytes / { memTotal = $2 }
    /^node_memory_MemAvailable_bytes / { memAvail = $2 }
    /^node_boot_time_seconds / { boot = $2 }
    /^node_time_seconds / { now = $2 }
    /^node_hwmon_temp_celsius\{/ { if ($NF > temp && $NF < 150) temp = $NF }
    /^node_filesystem_(size|avail)_bytes\{/ {
      fs = label($0, "fstype"); mp = label($0, "mountpoint"); dev = label($0, "device")
      if (fs ~ /^(tmpfs|ramfs|devtmpfs|overlay|squashfs|vfat|efivarfs|fuse.*|nsfs|9p|drvfs)$/) next
      if (mp != "/" && mp !~ /^\/(data|mnt|srv|home)/) next
      if (dev in seen && seen[dev] != mp) next
      seen[dev] = mp
      if ($0 ~ /^node_filesystem_size/) size[mp] = $NF; else avail[mp] = $NF
    }
    END {
      printf "{\"%s\":{\"cpus\":%d,\"idle\":%.2f,\"total\":%.2f,\"load\":%s,\"mem\":%s,\"uptime\":%d,\"temp\":%s,\"disks\":[", host, cpus, idle, total, load + 0, memTotal ? sprintf("%.3f", 1 - memAvail / memTotal) : "null", now - boot, temp ? temp : "null"
      n = 0
      for (mp in size) { if (size[mp] <= 0) continue; printf "%s{\"mount\":\"%s\",\"size\":%.0f,\"used\":%.3f}", n++ ? "," : "", mp, size[mp], 1 - avail[mp] / size[mp] }
      print "]}}"
    }' "$tmp/$h"
done | jq -sc 'add // {}'
