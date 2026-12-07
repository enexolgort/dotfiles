#!/usr/bin/env bash
# Pick how long the screen stays on when idle, then restart hypridle to apply it.

CONF="$HOME/.config/hypr/hypridle.conf"

current="$(sed -n 's/^[[:space:]]*timeout = \([0-9]*\).*# screen-off.*/\1/p' "$CONF")"
[ -n "$current" ] || { notify-send -a "Screen timeout" "No screen-off listener in $CONF"; exit 1; }

options=(1 2 5 10 15 20 30)
entries=""
for m in "${options[@]}"; do
    label="$m min"
    [ "$((m * 60))" = "$current" ] && label="$label (current)"
    entries+="$label"$'\n'
done

choice="$(printf '%s' "$entries" | "$HOME/.config/quickshell/scripts/qmenu.sh" -i -p "Screen off after")"
[ -z "$choice" ] && exit 0
minutes="${choice%% *}"
case "$minutes" in '' | *[!0-9]*) exit 0 ;; esac
secs=$((minutes * 60))

sed -i "s/^\([[:space:]]*timeout = \)[0-9]*\(.*# screen-off\)/\1$secs\2/" "$CONF"

# hypridle reads its config only at startup.
pkill -x hypridle
setsid -f hypridle >/dev/null 2>&1

notify-send -a "Screen timeout" "Screen turns off after $minutes min idle"
