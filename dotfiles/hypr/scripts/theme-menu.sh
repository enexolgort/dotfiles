#!/usr/bin/env bash
# Pick a theme in the bar's menu (quickshell/Menu.qml) and apply it everywhere (hypr/scripts/theme-apply.sh).

THEMES="$HOME/.config/hypr/themes"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/theme"
current="$(cat "$STATE" 2>/dev/null)"
current="${current:-catppuccin-mocha}"

entries=""
for f in "$THEMES"/*.theme; do
    name="$(basename "$f" .theme)"
    label="$(sed -n 's/^label=//p' "$f")"
    [ "$name" = "$current" ] && label="$label (current)"
    entries+="$label"$'\t'"$name"$'\n'
done

# Show the label, return the file name (-display-columns hides the tab).
choice="$(printf '%s' "$entries" | "$HOME/.config/quickshell/scripts/qmenu.sh" -i -p "Theme" -display-columns 1 -display-column-separator $'\t')"
[ -z "$choice" ] && exit 0
exec "$HOME/.config/hypr/scripts/theme-apply.sh" "${choice##*$'\t'}"
