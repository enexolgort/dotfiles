#!/usr/bin/env bash
# Bar heartbeat (quickshell/BackupPulse.qml): restic health from backup-health
# on mnemosyne, with its snapshots of the last 8 days (recentSnapshots, 0.2+).
# Every snapshot seen is also kept in $STATE, for older versions that only
# report the last one; "since" says where that knowledge starts.
set -uo pipefail

BACKUP_URL="${BACKUP_URL:-http://mnemosyne:3005/api/status}"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/backup-beats.json"
mkdir -p "$(dirname "$STATE")"
[ -s "$STATE" ] || jq -nc --arg now "$(date -u +%FT%TZ)" '{since: $now, beats: []}' >"$STATE"

if ! status="$(curl -fsS -m 8 "$BACKUP_URL" 2>/dev/null)"; then
  jq -c '. + {status: "unreachable"}' "$STATE"
  exit 0
fi

tmp="$(mktemp)"
jq -c --argjson s "$status" '
  (now - 8 * 86400) as $cut
  | if $s.recentSnapshots then .since = (now - 8 * 86400 | todate) else . end
  | .beats = ((.beats
      + ($s.recentSnapshots // [] | map({t: .time, added: (.addedBytes // 0)}))
      + (if $s.lastSnapshot then [{t: $s.lastSnapshot.time, added: ($s.lastSnapshot.addedBytes // 0)}] else [] end))
      | map(.t |= sub("\\.[0-9]+Z$"; "Z"))
      | unique_by(.t) | map(select((.t | fromdateiso8601) > $cut)))
' "$STATE" >"$tmp" && mv "$tmp" "$STATE"

jq -c --argjson s "$status" '. + {
  status: $s.status,
  ageHours: ($s.lastSnapshot.ageHours // null),
  count: ($s.snapshotCount // 0),
  drive: ($s.drive.usedPercent // null),
  problems: ($s.problems // [])
}' "$STATE"
