#!/bin/sh
# hyprpaper, falling back to swaybg.

CONF="$HOME/.config/hypr/hyprpaper.conf"
IMG="$(sed -n 's/^[[:space:]]*path[[:space:]]*=[[:space:]]*//p' "$CONF" 2>/dev/null | head -n 1)"

# hyprpaper runs until the session ends; a clean exit means nothing to do.
hyprpaper && exit 0

if [ -n "$IMG" ] && [ -f "$IMG" ]; then
    exec swaybg -m fill -i "$IMG"
fi
