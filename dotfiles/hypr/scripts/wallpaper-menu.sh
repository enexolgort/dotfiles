#!/usr/bin/env bash
# Wallpapers from ~/Pictures/Wallpapers (Super+W).
#   wallpaper-menu.sh             the bar's carousel (quickshell/WallpaperPicker.qml),
#                                 or its menu (quickshell/Menu.qml, rofi) without the bar
#   wallpaper-menu.sh --list      "@current <path>", then "<path><TAB><thumbnail>" per image
#   wallpaper-menu.sh --set PATH  apply PATH now and for the next login

DIR="$HOME/Pictures/Wallpapers"
CONF="$HOME/.config/hypr/hyprpaper.conf"
THUMBS="${XDG_CACHE_HOME:-$HOME/.cache}/wallpaper-menu/640"

notify() { notify-send -a "Wallpaper" "$1" "${2:-}"; }

# Small cached thumbnails: decoding full-size images (some are 15 MB) is slow.
list() {
    mkdir -p "$THUMBS"
    printf '@current %s\n' "$(sed -n 's/^[[:space:]]*path[[:space:]]*=[[:space:]]*//p' "$CONF" 2>/dev/null | head -n 1)"
    find "$DIR" -maxdepth 1 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -printf '%f\n' 2>/dev/null |
        sort | while IFS= read -r name; do
            thumb="$THUMBS/$name.png"
            if [ ! -f "$thumb" ] || [ "$DIR/$name" -nt "$thumb" ]; then
                magick "${DIR}/${name}[0]" -thumbnail 640x400^ -gravity center -extent 640x400 "$thumb" 2>/dev/null
            fi
            printf '%s\t%s\n' "$DIR/$name" "$thumb"
        done
}

set_wallpaper() {
    img="$1"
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
    "$HOME/.config/hypr/scripts/greeter-sync.sh" &
}

case "${1:-}" in
    --list) list; exit 0 ;;
    --set) set_wallpaper "${2:-}"; exit 0 ;;
esac

qs ipc call wallpapers toggle >/dev/null 2>&1 && exit 0

# Without the bar: a thumbnail grid in the menu.
choice="$(list | tail -n +2 | while IFS=$'\t' read -r path thumb; do
    printf '%s\0icon\x1f%s\n' "${path##*/}" "$thumb"
done | "$HOME/.config/quickshell/scripts/qmenu.sh" -i -p "Wallpaper" -show-icons -theme-str '
    window { width: 1000px; }
    listview { columns: 4; lines: 3; }
    element { orientation: vertical; children: [element-icon, element-text]; }
    element-icon { size: 200px; }
    element-text { horizontal-align: 0.5; }')"
[ -z "$choice" ] && exit 0
set_wallpaper "$DIR/$choice"
