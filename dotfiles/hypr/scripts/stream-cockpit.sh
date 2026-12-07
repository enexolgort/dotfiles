#!/bin/sh
# Toggles the stream cockpit (quickshell/Cockpit.qml); without the bar, the
# overlay project's dashboard opens in the browser instead.

qs ipc call cockpit toggle >/dev/null 2>&1 ||
    xdg-open "$HOME/Projects/OBS/dashboard.html"
