#!/usr/bin/env bash
# Paint the saved wallpaper on every screen (hyprpaper skips screens that
# connect after it starts).

CONF="$HOME/.config/hypr/hyprpaper.conf"
img="$(sed -n 's/^[[:space:]]*path[[:space:]]*=[[:space:]]*//p' "$CONF" 2>/dev/null | head -n 1)"
[ -n "$img" ] && [ -f "$img" ] || exit 0
pgrep -x hyprpaper >/dev/null || exit 0

# Give hyprpaper a moment to see the new output.
sleep 1
hyprctl monitors -j | jq -r '.[].name' | while read -r mon; do
    hyprctl hyprpaper wallpaper "$mon,$img,cover" >/dev/null
done
