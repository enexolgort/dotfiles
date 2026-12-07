#!/bin/sh
# Ask athena's local model (quickshell/Ask.qml). --selection sends the selected text along.

if [ "${1:-}" = "--selection" ]; then
    qs ipc call ask selection >/dev/null 2>&1 && exit 0
else
    qs ipc call ask toggle >/dev/null 2>&1 && exit 0
fi
notify-send -a Ask "Ask athena" "The bar isn't running: start it with Super+Shift+W."
