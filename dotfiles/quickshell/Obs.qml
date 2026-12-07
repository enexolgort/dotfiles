pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// State written by hypr/scripts/obs-stream.mjs; empty text while OBS is closed.
Singleton {
    id: obs
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") + "/obs-stream/"
    property var live: ({ text: "", class: [], tooltip: "" })
    property var mic: ({ text: "", class: [], tooltip: "" })
    readonly property bool running: (live.text ?? "") !== ""
    readonly property bool isLive: hasClass(live, "live")
    readonly property bool isWarn: hasClass(live, "warn")
    readonly property bool isRec: hasClass(live, "rec")
    readonly property bool micMuted: hasClass(mic, "muted")

    function hasClass(o, c) {
        return [].concat(o.class ?? []).indexOf(c) >= 0;
    }
    function parse(view) {
        try {
            return JSON.parse(view.text());
        } catch (e) {
            return { text: "", class: [], tooltip: "" };
        }
    }

    FileView {
        id: liveFile
        path: obs.dir + "live.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: obs.live = obs.parse(liveFile)
        onLoadFailed: obs.live = { text: "", class: [], tooltip: "" }
    }
    FileView {
        id: micFile
        path: obs.dir + "mic.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: obs.mic = obs.parse(micFile)
        onLoadFailed: obs.mic = { text: "", class: [], tooltip: "" }
    }
    // Watchdog: the daemon (normally started by hyprland.lua) can die unnoticed,
    // and the pill then vanishes. It exits by itself if another copy runs.
    // Its log: $XDG_RUNTIME_DIR/obs-stream/daemon.log. bash's `kill -0 ""` succeeds,
    // hence the empty-pid test.
    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: Quickshell.execDetached(["sh", "-c",
            `p="$(cat '${obs.dir}daemon.pid' 2>/dev/null)"; [ -n "$p" ] && kill -0 "$p" 2>/dev/null || exec setsid -f '${Run.hyprScripts}obs-stream.mjs' daemon >>'${obs.dir}daemon.log' 2>&1`])
    }

    // The directory only appears once the daemon runs; retry until then.
    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            liveFile.reload();
            micFile.reload();
        }
    }
}
