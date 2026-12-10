#!/usr/bin/env bash
# Google a query in a new floating browser window (the app launcher's "f: words").
# Only the active window is floated: an address-targeted dispatch once crashed Hyprland 0.55.

query="$*"
[ -z "$query" ] && exit 0
url="https://www.google.com/search?q=$(jq -rn --arg q "$query" '$q | @uri')"

browser="$(xdg-settings get default-web-browser 2>/dev/null)"
browser="${browser%.desktop}"
command -v "$browser" >/dev/null || browser=firefox

before="$(hyprctl clients -j | jq -r '.[].address')"
"$browser" --new-window "$url" >/dev/null 2>&1 &
disown

# The browser may hand the URL to its running instance, so wait for a new window
# to take focus instead of tracking our own process.
for _ in $(seq 50); do
    sleep 0.1
    win="$(hyprctl activewindow -j)"
    addr="$(jq -r '.address // empty' <<<"$win")"
    if [ -z "$addr" ] || grep -qx "$addr" <<<"$before"; then
        continue
    fi
    # Same float, size and centring as Super+Space in keybinds.lua.
    read -r mx my mw mh < <(hyprctl monitors -j | jq -r '.[] | select(.focused) | "\(.x) \(.y) \(.width / .scale | floor) \(.height / .scale | floor)"')
    w=$((mw * 7 / 10)) h=$((mh * 7 / 10))
    hyprctl dispatch 'hl.dsp.window.float({ action = "enable" })' >/dev/null
    hyprctl dispatch "hl.dsp.window.resize({ x = $w, y = $h, relative = false })" >/dev/null
    hyprctl dispatch "hl.dsp.window.move({ x = $((mx + (mw - w) / 2)), y = $((my + (mh - h) / 2)), relative = false })" >/dev/null
    exit 0
done
