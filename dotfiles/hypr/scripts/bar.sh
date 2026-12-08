#!/usr/bin/env bash
# Runs the quickshell bar (dotfiles/quickshell).
#   bar.sh start    start it unless it runs (Hyprland autostart)
#   bar.sh toggle   hide/show it (Super+Shift+W)
#   bar.sh restart  restart it if it runs (e.g. after moving screens)

# NixOS wraps it (.quickshell-wrapped): match the command line, anchored at
# the program so a command merely mentioning quickshell is left alone.
PATTERN='^([^ ]*/)?(qs|quickshell)( |$)'
running() { pgrep -f "$PATTERN" >/dev/null; }
# The icon theme it starts with: theme-apply.sh restarts it when that changes.
ICONS_SEEN="${XDG_RUNTIME_DIR:-/tmp}/quickshell-icon-theme"
start() {
    sed -n '/^\[Icons\]/,/^\[/ s/^Theme=//p' "$HOME/.config/kdeglobals" 2>/dev/null | head -n 1 >"$ICONS_SEEN"
    setsid -f qs -n >/dev/null 2>&1
}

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
