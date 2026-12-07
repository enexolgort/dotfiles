#!/usr/bin/env bash
# dmenu in the quickshell bar (Menu.qml): reads lines on stdin, prints the
# choice, exits 1 when cancelled. Takes the rofi -dmenu options the hypr
# scripts use (-p, -password, -no-custom, -format i, -selected-row,
# -display-columns, -show-icons...), so without a running bar it hands the
# same arguments to rofi.

dir="${XDG_RUNTIME_DIR:-/tmp}/qmenu"
mkdir -p "$dir"
id="$$-$RANDOM"
in="$dir/$id.in"
out="$dir/$id.out"
trap 'rm -f "$in" "$out"' EXIT

cat >"$in"
mkfifo "$out"

qs="$(command -v qs || command -v quickshell)"
# Leading separator: qs would take an argument starting with "-" as its own option.
args="$(printf '\037%s' "$@")"
if [ -n "$qs" ] && "$qs" ipc call menu open "$id" "$args" >/dev/null 2>&1; then
    # Menu.qml writes "OK:<choice>" or "CANCEL" once it closes.
    reply="$(timeout 3600 cat "$out")"
    case "$reply" in
        OK:*) printf '%s\n' "${reply#OK:}" ;;
        *) exit 1 ;;
    esac
    exit 0
fi

rofi -dmenu "$@" <"$in"
