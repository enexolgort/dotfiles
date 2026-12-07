pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// State written by hypr/scripts/obs-stream.mjs; empty text while OBS is closed.
// cockpit.json feeds the cockpit (Cockpit.qml) and the hype level: chat, follows,
// subs, bits and raids fill it, it drains by itself, and a full meter bursts
// (Hype.qml) then drops back.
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
    property var cockpit: ({ scenes: [], viewers: [], events: [], chat: [], scene: "", lastFollow: null })
    property real hype: 0
    property real seenUntil: Date.now()
    signal burst

    function addHype(v) {
        hype = Math.min(1, hype + v);
        if (hype >= 1) {
            burst();
            hype = 0.35;
        }
    }
    function countHype() {
        const n = s => parseInt(s) || 1;
        const worth = {
            follow: () => 0.12,
            sub: () => 0.25,
            gift: e => 0.2 * Math.min(n(e.detail), 5),
            bits: e => 0.06 * Math.min(n(e.detail) / 100, 10),
            raid: () => 0.6
        };
        let add = 0;
        for (const m of cockpit.chat)
            if (m.t > seenUntil)
                add += 0.025;
        for (const e of cockpit.events)
            if (e.t > seenUntil)
                add += (worth[e.type] ?? (() => 0))(e);
        seenUntil = Math.max(seenUntil, ...cockpit.chat.map(m => m.t), ...cockpit.events.map(e => e.t));
        if (isLive && add > 0)
            addHype(add);
    }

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
        id: cockpitFile
        path: obs.dir + "cockpit.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                obs.cockpit = JSON.parse(text());
                obs.countHype();
            } catch (e) {}
        }
    }
    // Drains to half in about 45 s; empty off-stream.
    Timer {
        interval: 1000
        running: obs.hype > 0
        repeat: true
        onTriggered: obs.hype = obs.isLive ? Math.max(0, obs.hype * 0.985 - 0.001) : 0
    }
    IpcHandler {
        target: "hype"
        function burst(): void {
            obs.burst();
        }
        function add(amount: real): void {
            obs.addHype(amount);
        }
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
            cockpitFile.reload();
        }
    }
}
