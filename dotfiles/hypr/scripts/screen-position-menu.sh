#!/usr/bin/env bash
# Pick where the external screen sits relative to the laptop. monitors.lua
# reads the choice from STATE, so it survives reloads and reboots.

STATE="${XDG_STATE_HOME:-$HOME/.local/state}/hypr/external-position"

current="$(cat "$STATE" 2>/dev/null)"
current="${current:-left}"

entries=""
for p in left right above below; do
    label="$p"
    [ "$p" = "$current" ] && label="$label (current)"
    entries+="$label"$'\n'
done

choice="$(printf '%s' "$entries" | "$HOME/.config/quickshell/scripts/qmenu.sh" -i -p "External screen")"
choice="${choice%% *}"
case "$choice" in left | right | above | below) ;; *) exit 0 ;; esac

mkdir -p "$(dirname "$STATE")"
printf '%s\n' "$choice" >"$STATE"
hyprctl reload >/dev/null

# The bar keeps its old screen position; restart it if it's on.
"$HOME/.config/hypr/scripts/bar.sh" restart

notify-send -a "Screens" "External screen is now $choice the laptop"
