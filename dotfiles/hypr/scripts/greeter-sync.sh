#!/usr/bin/env bash
# Copies the session's look for the login screen (nixOS/greeter/shell.qml):
# the wallpaper, scaled down, and the theme's colours and font. The greeter
# runs as its own user and can't read the home folder. Does nothing on hosts
# without it (no /var/lib/qs-greeter). theme-apply.sh and wallpaper-menu.sh
# call it.
set -uo pipefail

DIR="${GREETER_LOOK:-/var/lib/qs-greeter}"
[ -d "$DIR" ] && [ -w "$DIR" ] || exit 0

wall="$(sed -n 's/^[[:space:]]*path[[:space:]]*=[[:space:]]*//p' "$HOME/.config/hypr/hyprpaper.conf" 2>/dev/null | head -n 1)"
if [ -f "$wall" ]; then
  magick "$wall" -resize '2560x1600^' -quality 88 "$DIR/wallpaper.jpg.tmp" && mv "$DIR/wallpaper.jpg.tmp" "$DIR/wallpaper.jpg"
fi

theme="$HOME/.config/quickshell/Theme.qml"
if [ -f "$theme" ]; then
  sed -nE 's/.*property color ([a-z0-9]+): "(#[0-9a-fA-F]{6})".*/\1\t\2/p' "$theme" |
    jq -Rsc --arg font "$(sed -nE 's/.*property string font: "([^"]+)".*/\1/p' "$theme" | head -n 1)" \
      '{colors: (split("\n") | map(select(. != "") | split("\t") | {(.[0]): .[1]}) | add), font: $font}' >"$DIR/colors.json.tmp" &&
    mv "$DIR/colors.json.tmp" "$DIR/colors.json"
fi
