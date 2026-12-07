pragma Singleton
import QtQuick
import Quickshell

// Script-backed modules (quickshell/scripts, one JSON line each).
Singleton {
    readonly property alias weather: weather
    readonly property alias fleet: fleet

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
}
