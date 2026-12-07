// Stream cockpit: a panel sliding in from the right (Super+Shift+G,
// hypr/scripts/stream-cockpit.sh), since OBS can't dock a browser on Wayland.
// Status and mic come from Obs.qml; scenes, viewers, Twitch events and chat
// from hypr/scripts/obs-stream.mjs's cockpit.json (read by Obs.qml), audio levels from its
// levels.json, written only while cockpit.open exists.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: cockpit

    property bool active: false
    readonly property var state: Obs.cockpit
    property var levels: ({ mic: 0, music: 0 })

    readonly property string dashboard: Run.home + "/Projects/OBS/dashboard.html"
    readonly property var glyphs: ({ follow: "\u{f04ce}", sub: "\u{f0450}", gift: "\u{f02a1}", bits: "\u{f0b09}", raid: "\u{f0ac8}" })
    readonly property var tones: ({ follow: Theme.mauve, sub: Theme.peach, gift: Theme.pink, bits: Theme.sapphire, raid: Theme.red })

    function toggle() {
        active = !active;
        Run.sh(active ? `touch '${Obs.dir}cockpit.open'` : `rm -f '${Obs.dir}cockpit.open'`);
    }
    function ago(t) {
        const s = (Date.now() - t) / 1000;
        return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + " min" : Math.floor(s / 3600) + " h";
    }

    IpcHandler {
        target: "cockpit"
        function toggle(): void {
            cockpit.toggle();
        }
    }

    FileView {
        id: levelsFile
        path: cockpit.active ? Obs.dir + "levels.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                cockpit.levels = JSON.parse(text());
            } catch (e) {}
        }
    }
    // Levels fall back to zero when OBS stops sending them.
    Timer {
        interval: 600
        running: cockpit.active
        repeat: true
        onTriggered: cockpit.levels = { mic: cockpit.levels.mic * 0.5, music: cockpit.levels.music * 0.5 }
    }

    LazyLoader {
        active: cockpit.active || slide.x < 1

        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors {
                top: true
                bottom: true
                right: true
            }
            margins.top: Theme.barHeight + 14
            margins.bottom: 10
            margins.right: 10
            implicitWidth: 440
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: cockpit.active ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            WlrLayershell.namespace: "quickshell-cockpit"
            color: "transparent"

            Rectangle {
                id: panel
                width: parent.width
                height: parent.height
                x: slide.x * (width + 20)
                radius: Theme.radius
                color: Qt.alpha(Theme.base, 0.96)
                border.width: 1
                border.color: Obs.isLive ? Theme.red : Theme.surface1
                focus: true
                Keys.onEscapePressed: cockpit.toggle()

                Column {
                    id: col
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    // Status, start/stop, browser dashboard.
                    Row {
                        width: parent.width
                        spacing: 6
                        BarButton {
                            text: Obs.running ? (Obs.live.text ?? "") : "OBS is closed"
                            color: Obs.isLive ? Theme.crust : Obs.isRec ? Theme.red : Theme.overlay0
                            background: Obs.isLive ? (Obs.isWarn ? Theme.peach : Theme.red) : Theme.surface0
                            bold: true
                            fontScale: 1.15
                            implicitHeight: 32
                            tooltip: Obs.running ? (Obs.isLive ? "Stop the stream (asks first)" : "Start the stream (asks first)") : ""
                            onLeftClicked: if (Obs.running) Run.script("obs-stream.mjs live")
                        }
                        BarButton {
                            visible: Obs.running
                            text: Obs.mic.text ?? ""
                            color: Obs.micMuted ? Theme.crust : Theme.green
                            background: Obs.micMuted ? Theme.red : Theme.surface0
                            implicitHeight: 32
                            tooltip: "Mute / unmute the mic (Super+M)"
                            onLeftClicked: Run.script("obs-stream.mjs mic")
                        }
                        Item { width: 1; height: 1 }
                        BarButton {
                            text: "\u{f059f}"
                            color: Theme.subtext0
                            implicitHeight: 32
                            tooltip: "Open the full dashboard in the browser"
                            onLeftClicked: Run.sh(`xdg-open '${cockpit.dashboard}'`)
                        }
                        BarButton {
                            text: "\u{f0156}"
                            color: Theme.subtext0
                            implicitHeight: 32
                            tooltip: "Close (Escape)"
                            onLeftClicked: cockpit.toggle()
                        }
                    }

                    Text {
                        visible: Obs.running
                        width: parent.width
                        text: (Obs.live.tooltip ?? "").split("\n").filter(l => !l.startsWith("Clic")).join("  ·  ")
                        wrapMode: Text.Wrap
                        color: Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }

                    // Viewers over the stream.
                    Rectangle {
                        width: parent.width
                        height: 86
                        radius: Theme.radius - 4
                        color: Theme.mantle
                        Text {
                            x: 10
                            y: 6
                            text: "\u{f0208}  " + (cockpit.state.viewers.length ? cockpit.state.viewers[cockpit.state.viewers.length - 1].v + " viewers  ·  peak " + Math.max(...cockpit.state.viewers.map(p => p.v)) : "no viewers yet")
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 1
                            font.bold: true
                        }
                        Canvas {
                            id: graph
                            anchors.fill: parent
                            anchors.topMargin: 26
                            anchors.margins: 8
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const pts = cockpit.state.viewers;
                                if (pts.length < 2)
                                    return;
                                const max = Math.max(1, ...pts.map(p => p.v));
                                const t0 = pts[0].t, t1 = pts[pts.length - 1].t;
                                const X = p => (p.t - t0) / Math.max(1, t1 - t0) * width;
                                const Y = p => height - p.v / max * (height - 2) - 1;
                                ctx.beginPath();
                                ctx.moveTo(0, height);
                                pts.forEach(p => ctx.lineTo(X(p), Y(p)));
                                ctx.lineTo(width, height);
                                ctx.closePath();
                                ctx.fillStyle = Qt.alpha(Theme.mauve, 0.25);
                                ctx.fill();
                                ctx.beginPath();
                                pts.forEach((p, i) => i ? ctx.lineTo(X(p), Y(p)) : ctx.moveTo(X(p), Y(p)));
                                ctx.strokeStyle = Theme.mauve;
                                ctx.lineWidth = 2;
                                ctx.stroke();
                            }
                            Connections {
                                target: cockpit
                                function onStateChanged() {
                                    graph.requestPaint();
                                }
                            }
                        }
                    }

                    // Audio meters.
                    Repeater {
                        model: [{ label: "\u{f036c} Mic", key: "mic" }, { label: "\u{f057e} Desktop", key: "music" }]
                        delegate: Row {
                            id: meter
                            required property var modelData
                            readonly property real v: cockpit.levels[modelData.key] ?? 0
                            spacing: 10
                            Text {
                                width: 90
                                text: meter.modelData.label
                                color: meter.modelData.key === "mic" && Obs.micMuted ? Theme.red : Theme.subtext0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 1
                            }
                            Rectangle {
                                width: col.width - 100
                                height: 8
                                radius: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.surface0
                                Rectangle {
                                    width: parent.width * Math.min(1, meter.v)
                                    height: parent.height
                                    radius: 4
                                    color: meter.v > 0.9 ? Theme.red : meter.v > 0.7 ? Theme.yellow : Theme.green
                                    opacity: meter.modelData.key === "mic" && Obs.micMuted ? 0.3 : 1
                                    Behavior on width { NumberAnimation { duration: 90 } }
                                }
                            }
                        }
                    }

                    // Scenes.
                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: cockpit.state.scenes
                            delegate: BarButton {
                                required property string modelData
                                readonly property bool current: modelData === cockpit.state.scene
                                text: modelData
                                implicitHeight: 28
                                color: current ? Theme.crust : Theme.text
                                background: current ? Theme.mauve : Theme.surface0
                                bold: current
                                onLeftClicked: Quickshell.execDetached([Run.hyprScripts + "obs-stream.mjs", "scene", modelData])
                            }
                        }
                    }

                    // Last follower, then recent events.
                    Rectangle {
                        visible: cockpit.state.lastFollow !== null
                        width: parent.width
                        height: 50
                        radius: Theme.radius - 4
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.alpha(Theme.mauve, 0.35) }
                            GradientStop { position: 1; color: Theme.mantle }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 12
                            Text {
                                text: "LAST FOLLOWER"
                                color: Theme.subtext0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 3
                                font.letterSpacing: 2
                            }
                            Text {
                                text: (cockpit.state.lastFollow?.name ?? "") + "  ·  " + cockpit.ago(cockpit.state.lastFollow?.t ?? 0)
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + 3
                                font.bold: true
                            }
                        }
                    }
                    Column {
                        width: parent.width
                        spacing: 3
                        Repeater {
                            model: cockpit.state.events.filter(e => e.type !== "follow" || e !== cockpit.state.lastFollow).slice(0, 4)
                            delegate: Text {
                                required property var modelData
                                width: col.width
                                elide: Text.ElideRight
                                text: `<font color="${cockpit.tones[modelData.type]}">${cockpit.glyphs[modelData.type]}</font>  <b>${modelData.name}</b>  ${modelData.detail}  <font color="${Theme.overlay0}">${cockpit.ago(modelData.t)}</font>`
                                textFormat: Text.StyledText
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 1
                            }
                        }
                    }

                    // Chat: the rest of the height.
                    Rectangle {
                        width: parent.width
                        height: col.height - y
                        radius: Theme.radius - 4
                        color: Theme.mantle

                        Text {
                            visible: cockpit.state.chat.length === 0
                            anchors.centerIn: parent
                            text: "Chat is quiet"
                            color: Theme.overlay0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                        }
                        ListView {
                            id: chat
                            anchors.fill: parent
                            anchors.margins: 8
                            clip: true
                            spacing: 4
                            model: cockpit.state.chat
                            verticalLayoutDirection: ListView.BottomToTop
                            // Newest at the bottom.
                            delegate: Text {
                                required property var modelData
                                required property int index
                                readonly property var m: cockpit.state.chat[cockpit.state.chat.length - 1 - index]
                                width: chat.width
                                wrapMode: Text.Wrap
                                textFormat: Text.StyledText
                                text: `<b><font color="${m.color || Theme.lavender}">${m.user}</font></b>  ${m.text.replace(/&/g, "&amp;").replace(/</g, "&lt;")}`
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                            }
                        }
                    }
                }
            }
        }
    }

    // 0 = shown, 1 = off to the right; drives the slide outside the loader.
    Item {
        id: slide
        x: cockpit.active ? 0 : 1
        Behavior on x {
            NumberAnimation {
                duration: Theme.anim + 80
                easing.type: Easing.OutCubic
            }
        }
    }
}
