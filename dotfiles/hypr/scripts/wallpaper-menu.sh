#!/usr/bin/env bash
# Pick a wallpaper from ~/Pictures/Wallpapers in the bar's menu (quickshell/Menu.qml) and apply it.

DIR="$HOME/Pictures/Wallpapers"
CONF="$HOME/.config/hypr/hyprpaper.conf"

THUMBS="${XDG_CACHE_HOME:-$HOME/.cache}/wallpaper-menu"

notify() { notify-send -a "Wallpaper" "$1" "${2:-}"; }

mkdir -p "$THUMBS"

# Small cached thumbnails: the menu decodes full-size images (some are 15 MB) slowly.
entries() {
    find "$DIR" -maxdepth 1 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -printf '%f\n' 2>/dev/null |
        sort | while IFS= read -r name; do
            thumb="$THUMBS/$name.png"
            if [ ! -f "$thumb" ] || [ "$DIR/$name" -nt "$thumb" ]; then
                magick "${DIR}/${name}[0]" -thumbnail 320x200^ -gravity center -extent 320x200 "$thumb" 2>/dev/null
            fi
            printf '%s\0icon\x1f%s\n' "$name" "$thumb"
        done
}

choice="$(entries | "$HOME/.config/quickshell/scripts/qmenu.sh" -i -p "Wallpaper" -show-icons -theme-str '
    window { width: 1000px; }
    listview { columns: 4; lines: 3; }
    element { orientation: vertical; children: [element-icon, element-text]; }
    element-icon { size: 200px; }
    element-text { horizontal-align: 0.5; }')"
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
