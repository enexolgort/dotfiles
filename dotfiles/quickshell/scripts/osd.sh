#!/usr/bin/env bash
# Brightness keys: change it, then show it in the bar's OSD (Osd.qml).
#   osd.sh brightness 5%+ | 5%-
# Volume needs no helper: Osd.qml follows PipeWire.

case "${1:-}" in
    brightness)
        # -n: never down to 0 (a black screen).
        pct="$(brightnessctl -m -n set "${2:?}" | cut -d, -f4)"
        pct="${pct%\%}"
        [ -n "$pct" ] && qs ipc call osd brightness "$pct" >/dev/null 2>&1
        ;;
    *)
        echo "usage: osd.sh brightness <brightnessctl value>" >&2
        exit 1
        ;;
esac
