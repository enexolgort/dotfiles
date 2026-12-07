#!/usr/bin/env bash
# Lists the Hyprland shortcuts in the bar's menu (quickshell/Menu.qml), read
# live from keybinds.lua so the list can't drift from the real binds. Click
# again (or Escape) to close: the menu toggles on the same prompt.

CONF="$HOME/.config/hypr/keybinds.lua"
PROMPT="Shortcuts"

[ -r "$CONF" ] || { notify-send -a "$PROMPT" "Can't read $CONF"; exit 1; }

list="$(awk '
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function keyname(k) {
    gsub(/mainMod \.\. "/, "Super", k); gsub(/"/, "", k)
    gsub(/SHIFT/, "Shift", k); gsub(/CTRL/, "Ctrl", k); gsub(/ALT/, "Alt", k)
    sub(/ left$/, " ←", k); sub(/ right$/, " →", k); sub(/ up$/, " ↑", k); sub(/ down$/, " ↓", k)
    sub(/mouse:272/, "Left drag", k); sub(/mouse:273/, "Right drag", k)
    sub(/^XF86/, "", k)
    return k
}
# Turns the action into a short label.
function label(a,   s, m) {
    if (a ~ /exec_cmd\(terminal\)/)    return "Terminal"
    if (a ~ /exec_cmd\(menu\)/)        return "App launcher"
    if (a ~ /exec_cmd\(fileManager\)/) return "File manager"
    if (a ~ /exec_cmd\(browser\)/)     return "Browser"
    if (match(a, /scripts\/[^"]*/)) {
        s = substr(a, RSTART + 8, RLENGTH - 8)
        sub(/\.(sh|mjs)/, "", s); gsub(/-/, " ", s)
        sub(/^obs stream mic$/, "OBS mic mute", s); sub(/^obs/, "OBS", s)
        sub(/^ssh/, "SSH", s); sub(/^wifi/, "WiFi", s)
        sub(/^ask athena +selection$/, "ask athena about the selection", s)
        sub(/^bar toggle$/, "hide/show the bar", s);
        return toupper(substr(s, 1, 1)) substr(s, 2)
    }
    if (a ~ /window\.close/)      return "Close window"
    if (a ~ /window\.fullscreen/) return "Fullscreen"
    if (a ~ /window\.drag/)       return "Move window"
    if (a ~ /dsp\.exit/)          return "Exit Hyprland"
    if (match(a, /direction = "[a-z]+"/)) {
        s = substr(a, RSTART + 13, RLENGTH - 14)
        return (a ~ /window\.move/ ? "Move window " : "Focus ") s
    }
    if (a ~ /window\.resize/)     return "Resize window"
    if (a ~ /grim -g/)            return "Screenshot (region)"
    if (a ~ /grim/)               return "Screenshot (full)"
    if (a ~ /cliphist/)           return "Clipboard history"
    if (a ~ /switchxkblayout/)    return "Next keyboard layout"
    if (a ~ /set-mute @DEFAULT_AUDIO_SOURCE@/) return "Mic mute"
    if (a ~ /set-mute/)           return "Mute"
    if (a ~ /set-volume.*\+/)     return "Volume up"
    if (a ~ /set-volume/)         return "Volume down"
    if (a ~ /osd\.sh brightness.*\+/) return "Brightness up"
    if (a ~ /osd\.sh brightness/) return "Brightness down"
    if (a ~ /playerctl/) {
        s = a; sub(/.*playerctl /, "", s); sub(/".*/, "", s)
        return "Media " s
    }
    if (a ~ /dashboard\.html/)    return "OBS dashboard"
    if (match(a, /exec_cmd\("[^" ]*/)) return substr(a, RSTART + 10, RLENGTH - 10)
    return ""
}
/hl\.bind\(/ && $0 !~ /\.\. code/ {
    line = $0
    note = ""
    if (match(line, /\) -- .*$/)) { note = substr(line, RSTART + 5); line = substr(line, 1, RSTART) }
    split(line, p, ", ")
    k = p[1]; sub(/.*hl\.bind\(/, "", k)
    a = substr(line, index(line, ", ") + 2)
    d = note != "" ? note : label(a)
    if (d == "") d = (a ~ /function/ ? "Toggle floating, centred" : trim(a))
    printf "%-26s %s\n", keyname(k), d
}
END {
    printf "%-26s %s\n", "Super + 1…0", "Go to workspace 1–10"
    printf "%-26s %s\n", "Super + Shift + 1…0", "Move window to workspace 1–10"
}' "$CONF")"

printf '%s\n' "$list" | "$HOME/.config/quickshell/scripts/qmenu.sh" -i -no-custom -p "$PROMPT" \
    -theme-str 'window { width: 760px; } listview { lines: 16; }' >/dev/null
