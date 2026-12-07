#!/bin/sh
# The bar's lock screen (quickshell/Lock.qml), or hyprlock without the bar.
# Either way OBS shows its pause scene with the mic muted until unlock.

# Don't stack lock screens; the bar's ignores a second call.
pidof hyprlock >/dev/null 2>&1 && exit 0
qs ipc call lock lock >/dev/null 2>&1 && exit 0

# While live or recording, OBS shows the pause scene with the mic muted until unlock.
STREAM="$HOME/.config/hypr/scripts/obs-stream.mjs"
"$STREAM" lock
hyprlock
"$STREAM" unlock
