#!/usr/bin/env bash
# Pick a wallpaper from ~/Pictures/Wallpapers with rofi and apply it.

DIR="$HOME/Pictures/Wallpapers"
CONF="$HOME/.config/hypr/hyprpaper.conf"

notify() { notify-send -a "Wallpaper" "$1" "${2:-}"; }

choice="$(find "$DIR" -maxdepth 1 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -printf '%f\n' 2>/dev/null |
    sort | rofi -dmenu -i -p "Wallpaper")"
[ -z "$choice" ] && exit 0

img="$DIR/$choice"
[ -f "$img" ] || { notify "Not found" "$img"; exit 1; }

# Persist for the next login; wallpaper.sh and swaybg read the same file.
if [ -f "$CONF" ]; then
    esc="$(printf '%s' "$img" | sed 's/[&|\\]/\\&/g')"
    sed -i "s|^\([[:space:]]*path[[:space:]]*=[[:space:]]*\).*|\1$esc|" "$CONF"
fi

# Named per monitor: over IPC an empty monitor only reaches one output.
if pgrep -x hyprpaper >/dev/null; then
    hyprctl monitors -j | jq -r '.[].name' | while read -r mon; do
        hyprctl hyprpaper wallpaper "$mon,$img,cover" >/dev/null
    done
else
    pkill -x swaybg
    setsid -f swaybg -m fill -i "$img" >/dev/null 2>&1
fi
