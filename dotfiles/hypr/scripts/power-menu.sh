#!/bin/sh
# Toggles the power menu (quickshell/Power.qml): lock, sign out, suspend,
# hibernate, restart, shut down.

qs ipc call power toggle >/dev/null 2>&1 ||
    notify-send -a Power "Power menu" "The bar isn't running: start it with Super+Shift+W."
