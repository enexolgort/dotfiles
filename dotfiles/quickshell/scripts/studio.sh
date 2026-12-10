#!/usr/bin/env bash
# The screenshot studio (quickshell/Studio.qml).
#   studio.sh shot region|window|screen     -> prints the PNG's path, or nothing if cancelled
#   studio.sh record region|window|screen [mic]  -> records until "stop"; prints the video's path when done
#   studio.sh stop
#   studio.sh upload FILE                   -> prints the link
# Shots go to ~/Pictures/Screenshots, recordings to ~/Videos/Recordings.
# Uploads go to the share on mnemosyne (shareEnable, nixOS/common/share.nix).
set -uo pipefail

SHARE_HOST="${STUDIO_SHARE_HOST:-mnemosyne}"
SHARE_DIR="${STUDIO_SHARE_DIR:-/data/share}"
SHARE_URL="${STUDIO_SHARE_URL:-http://mnemosyne:8788}"
pidfile="${XDG_RUNTIME_DIR:-/tmp}/studio-recorder.pid"
stamp="$(date +%Y-%m-%d_%H-%M-%S)"

# slurp's default faint white tint is invisible on light themes: dim the screen instead.
look=(-b 00000066 -c ffffffee -s 00000000 -w 2)

# The area to capture, as grim -g / wf-recorder -g take it, or "output:NAME".
area() {
  case "$1" in
    region) slurp -d "${look[@]}" ;;
    window)
      # Windows on the visible workspaces, to pick one with a click.
      hyprctl -j clients | jq -r --argjson ws "$(hyprctl -j monitors | jq '[.[].activeWorkspace.id]')" \
        '.[] | select(.workspace.id as $w | $ws | index($w)) | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"' | slurp -r "${look[@]}" ;;
    screen) echo "output:$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')" ;;
    *) return 1 ;;
  esac
}

case "${1:-}" in
  shot)
    a="$(area "${2:-region}")" || exit 0
    [ -n "$a" ] || exit 0
    mkdir -p ~/Pictures/Screenshots
    f=~/Pictures/Screenshots/"$stamp.png"
    if [[ "$a" == output:* ]]; then grim -o "${a#output:}" "$f"; else grim -g "$a" "$f"; fi && echo "$f"
    ;;
  record)
    [ -e "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null && exit 1
    a="$(area "${2:-region}")" || exit 0
    [ -n "$a" ] || exit 0
    mkdir -p ~/Videos/Recordings
    f=~/Videos/Recordings/"$stamp.mp4"
    args=(-f "$f")
    if [[ "$a" == output:* ]]; then args+=(-o "${a#output:}"); else args+=(-g "$a"); fi
    [ "${3:-}" = mic ] && args+=(--audio)
    wf-recorder "${args[@]}" >/dev/null 2>&1 &
    echo $! >"$pidfile"
    echo "recording"
    wait
    rm -f "$pidfile"
    [ -s "$f" ] && echo "$f"
    ;;
  stop)
    [ -e "$pidfile" ] && kill -INT "$(cat "$pidfile")" 2>/dev/null
    ;;
  upload)
    f="${2:?file}"
    # A name nobody guesses from the date alone.
    name="$(date +%Y%m%d)-$(head -c 6 /dev/urandom | base64 | tr -dc 'a-zA-Z0-9' | head -c 8).${f##*.}"
    scp -q -o BatchMode=yes -o ConnectTimeout=5 "$f" "$SHARE_HOST:$SHARE_DIR/$name" && echo "$SHARE_URL/$name"
    ;;
  *)
    echo "usage: studio.sh shot|record|stop|upload ..." >&2
    exit 2
    ;;
esac
