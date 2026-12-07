pragma Singleton
import QtQuick
import Quickshell

// Script-backed modules (quickshell/scripts, one JSON line each).
Singleton {
    readonly property alias weather: weather
    readonly property alias fleet: fleet
    readonly property alias backups: backups

    ScriptJson {
        id: weather
        command: Run.scripts + "weather.sh"
        interval: 900000
    }
    ScriptJson {
        id: fleet
        command: Run.scripts + "fleet-status.sh"
        interval: 60000
    }
    ScriptJson {
        id: backups
        command: Run.scripts + "backup-beats.sh"
        interval: 600000
    }
}
