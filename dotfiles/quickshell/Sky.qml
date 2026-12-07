pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What the wallpaper layer draws (Weather.qml): the weather feed's sky, or one
// forced for a minute with `qs ipc call sky force rain|heavy|storm|snow|sleet|fog|clear`.
Singleton {
    id: sky
    property string forced: ""
    readonly property string kind: forced !== "" ? forced : (Feeds.weather.data.sky ?? "clear")

    IpcHandler {
        target: "sky"
        function force(kind: string): void {
            sky.forced = kind;
            reset.restart();
        }
    }
    Timer {
        id: reset
        interval: 60000
        onTriggered: sky.forced = ""
    }
}
