#!/usr/bin/env bash
# Runs the quickshell bar (dotfiles/quickshell).
#   bar.sh start    start it unless it runs (Hyprland autostart)
#   bar.sh toggle   hide/show it (Super+Shift+W)
#   bar.sh restart  restart it if it runs (e.g. after moving screens)

# NixOS wraps it (.quickshell-wrapped): match the command line, anchored at
# the program so a command merely mentioning quickshell is left alone.
PATTERN='^([^ ]*/)?(qs|quickshell)( |$)'
running() { pgrep -f "$PATTERN" >/dev/null; }
start() { setsid -f qs -n >/dev/null 2>&1; }

case "${1:-start}" in
    start) running || start ;;
    toggle) if running; then pkill -f "$PATTERN"; else start; fi ;;
    restart)
        if running; then
            pkill -f "$PATTERN"
            sleep 0.5
            start
        fi
        ;;
    *)
        echo "usage: bar.sh start|toggle|restart" >&2
        exit 1
        ;;
esac
