#!/usr/bin/env bash
# Clipboard history for quickshell/Clipboard.qml: the last 100 cliphist
# entries as JSON, newest first. Images get a thumbnail, made once in
# ~/.cache/quickshell/clipboard/.
set -uo pipefail

CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/clipboard"
mkdir -p "$CACHE"

cliphist list 2>/dev/null | head -n 100 | while IFS=$'\t' read -r id text; do
  image=""
  # cliphist shows images as "[[ binary data 52 KiB png 1920x1080 ]]".
  if [[ "$text" == "[[ binary data"* ]]; then
    image="$CACHE/$id.png"
    [ -s "$image" ] || printf '%s\t%s\n' "$id" "$text" | cliphist decode 2>/dev/null |
      magick - -thumbnail '480x270>' "$image" 2>/dev/null || image=""
  fi
  jq -nc --arg id "$id" --arg text "$text" --arg image "$image" '{id: $id, text: $text, image: $image}'
done | jq -sc .

# Thumbnails of entries no longer in the history.
find "$CACHE" -name '*.png' -mtime +7 -delete 2>/dev/null
