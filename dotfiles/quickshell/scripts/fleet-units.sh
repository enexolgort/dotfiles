#!/usr/bin/env bash
# A server's services for the constellation (quickshell/FleetMap.qml), over
# SSH. The server lets the main user start, restart and read logs without
# sudo (metricsEnable, nixOS/common/metrics.nix).
#   fleet-units.sh list HOST          -> [{unit, desc, active, sub, result, since}]
#   fleet-units.sh restart HOST UNIT  -> systemctl's error, if any
#   fleet-units.sh logs HOST UNIT     -> the last 60 journal lines
set -uo pipefail

# The ones worth a button: what the homelab runs, any failed unit, the backups.
INTERESTING='^(jellyfin|forgejo|forgejo-runner|gitea-runner-.*|homepage-dashboard|couchdb|immich-server|immich-machine-learning|docker|docker-.*|podman-.*|tailscaled|sshd|static-web-server|backup-health|vault-gardener.*|ollama|open-webui|n8n|transmission|yt-dlp.*|searx|samba-smbd|prometheus-node-exporter|restic-backups-.*)\.service$'

action="${1:-}"
host="${2:?host}"
unit="${3:-}"
if [ -n "$unit" ] && ! [[ "$unit" =~ ^[A-Za-z0-9@._-]+\.service$ ]]; then
  echo "bad unit name" >&2
  exit 2
fi
remote() { ssh -o BatchMode=yes -o ConnectTimeout=5 "$host" "$@"; }

case "$action" in
  list)
    remote "systemctl list-units --type=service --all --no-legend --plain | awk '{print \$1}' |
      grep -E '$INTERESTING' | xargs -r systemctl show -p Id,Description,ActiveState,SubState,Result,ActiveEnterTimestamp;
      systemctl list-units --state=failed --no-legend --plain | awk '{print \$1}' | grep -vE '$INTERESTING' |
      xargs -r systemctl show -p Id,Description,ActiveState,SubState,Result,ActiveEnterTimestamp" |
      awk -F= -v OFS='\t' '
        $1 == "Id" { id = $2 } $1 == "Description" { d = substr($0, 13) } $1 == "ActiveState" { a = $2 }
        $1 == "SubState" { s = $2 } $1 == "Result" { r = $2 }
        $1 == "ActiveEnterTimestamp" { print id, d, a, s, r, substr($0, 22) }' |
      jq -Rsc 'split("\n") | map(select(. != "") | split("\t") | {unit: .[0], desc: .[1], active: .[2], sub: .[3], result: .[4], since: .[5]})
        | unique_by(.unit) | sort_by((if .active == "failed" then 0 else 1 end), .unit)'
    ;;
  restart)
    remote systemctl restart "$unit" 2>&1
    ;;
  logs)
    remote journalctl -u "$unit" -n 60 --no-pager -o short 2>&1 | cut -c1-400
    ;;
  *)
    echo "usage: fleet-units.sh list|restart|logs HOST [UNIT]" >&2
    exit 2
    ;;
esac
