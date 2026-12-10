// athena's briefing, on the wallpaper of the first screen: an n8n workflow
// on athena (doc/n8n-briefing.json) gathers the fleet's news and athena's
// model sums it up. Fetched once a day, at the bar's start or the first
// check after 05:00, and kept in a state file so theme changes and bar
// restarts don't ask again (athena's model has one slot, shared with Ask).
// Rows open their link; the owl refreshes it, the speaker reads it aloud with
// Piper (never while live). `qs ipc call briefing refresh` fetches it again.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: brief

    property string url: "http://athena:5678/webhook/briefing"
    // Sent for the weather; empty lets wttr.in guess from the public IP, as
    // the bar's weather does (quickshell/scripts/weather.sh).
    property string location: Quickshell.env("WEATHER_LOCATION") ?? ""
    property string voice: Quickshell.env("HOME") + "/.local/share/piper/voice.onnx" // scripts/post-install.sh

    property string day: ""   // toDateString() of the briefing shown
    property string summary: ""
    property var items: []    // { icon, text, url }
    property bool loading: false
    onLoadingChanged: Athena.fetching = loading
    onSummaryChanged: Athena.briefing = summary
    property string error: ""

    function today() {
        return new Date().toDateString();
    }
    function refresh() {
        if (loading)
            return;
        error = "";
        loading = true;
        speech.running = false;
        req.running = true;
    }
    function speak() {
        if (speech.running)
            speech.running = false;
        else if (summary !== "" && !Notifs.stream)
            speech.running = true;
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/quickshell/briefing.json"
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text());
                brief.day = j.day ?? "";
                brief.summary = j.summary ?? "";
                brief.items = j.items ?? [];
            } catch (e) {}
        }
    }

    // At start, once the state file had its chance to load, then every 10
    // minutes: a failed fetch is retried, and a new day brings a new one.
    Timer {
        interval: 3000
        running: true
        onTriggered: if (brief.day !== brief.today()) brief.refresh()
    }
    Timer {
        interval: 10 * 60 * 1000
        running: true
        repeat: true
        onTriggered: if (brief.day !== brief.today() && new Date().getHours() >= 5) brief.refresh()
    }

    IpcHandler {
        target: "briefing"
        function refresh(): void {
            brief.refresh();
        }
    }

    Process {
        id: req
        command: ["curl", "-sSf", "--max-time", "300", "-G", brief.url, "--data-urlencode", "location=" + brief.location]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "")
                    return;
                try {
                    const j = JSON.parse(text);
                    brief.day = brief.today();
                    brief.summary = j.summary ?? "";
                    brief.items = j.items ?? [];
                    file.setText(JSON.stringify({ day: brief.day, summary: brief.summary, items: brief.items }, null, 1));
                } catch (e) {
                    brief.error = "Hoo. The briefing came back garbled.";
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") brief.error = "Hoo. athena didn't answer (" + text.trim().replace(/^curl: \(\d+\) /, "") + ")"
        }
        onExited: brief.loading = false
    }

    // exec: stopping the process stops the playback too.
    Process {
        id: speech
        onRunningChanged: Athena.speaking = running
        command: ["sh", "-c", "command -v piper >/dev/null && [ -f \"$1\" ] || exec notify-send -a athena 'Read aloud' 'Needs piper (piper-tts, home-desktop.nix) and a voice (post-install.sh)'; f=\"${XDG_RUNTIME_DIR:-/tmp}/athena-briefing.wav\"; printf %s \"$2\" | piper -m \"$1\" -f \"$f\" && exec pw-play \"$f\"", "sh", brief.voice, brief.summary]
    }

    PanelWindow {
        id: desk
        screen: Quickshell.screens[0]
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "quickshell-briefing"
        color: "transparent"
        // Only the card takes clicks; the rest of the desktop stays clickable.
        mask: Region {
            item: card
        }

        readonly property var workspace: Hyprland.monitorFor(screen)?.activeWorkspace ?? null
        readonly property bool fullscreen: workspace?.hasFullscreen ?? false
        readonly property bool busy: (workspace?.toplevels?.values?.length ?? 0) > 0

        Rectangle {
            id: card
            x: Math.round(desk.height * 0.07) - 40 // lined up with the clock's pane (Desk.qml)
            y: Theme.barHeight + Math.round(desk.height * 0.05)
            width: Math.min(500, desk.width * 0.4)
            height: col.implicitHeight + 40
            radius: 22
            // Frosted glass, as the clock: above the layer rule's ignore_alpha.
            color: Qt.alpha(Theme.base, 0.42)
            border.width: 1
            border.color: brief.loading ? Qt.alpha(Theme.peach, 0.6) : Qt.alpha("white", 0.28)
            visible: !desk.fullscreen && (brief.summary !== "" || brief.loading || brief.error !== "")
            opacity: desk.busy ? 0.4 : 1
            Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
            Behavior on height { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

            Column {
                id: col
                x: 22
                y: 20
                width: card.width - 44
                spacing: 12

                Item {
                    width: parent.width
                    height: owl.implicitHeight

                    Text {
                        id: owl
                        text: "\u{f03d2}"
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 10
                        color: brief.error !== "" && brief.summary === "" ? Theme.red : brief.loading ? Theme.peach : Theme.mauve
                        SequentialAnimation on rotation {
                            running: brief.loading
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) owl.rotation = 0
                            NumberAnimation { to: -14; duration: 500; easing.type: Easing.InOutSine }
                            PauseAnimation { duration: 300 }
                            NumberAnimation { to: 10; duration: 600; easing.type: Easing.InOutSine }
                            PauseAnimation { duration: 400 }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: brief.refresh()
                        }
                    }
                    Text {
                        anchors.left: owl.right
                        anchors.leftMargin: 10
                        anchors.verticalCenter: owl.verticalCenter
                        text: "athena · " + (brief.day === "" ? "briefing" : brief.day === brief.today() ? Qt.formatDate(new Date(), "dddd d MMMM") : "yesterday's news")
                        color: Theme.mauve
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 2
                        font.bold: true
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: owl.verticalCenter
                        visible: brief.summary !== ""
                        text: speech.running ? "\u{f04db}" : "\u{f057e}"
                        color: speech.running ? Theme.peach : Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 4
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: brief.speak()
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: text !== ""
                    text: brief.summary !== "" ? brief.summary : brief.loading ? "Gathering the news from the fleet…" : brief.error
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: brief.summary !== "" ? Theme.text : brief.loading ? Theme.peach : Theme.red
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 1
                    font.italic: brief.summary === ""
                    lineHeight: 1.2
                }

                Column {
                    width: parent.width
                    spacing: 0
                    Repeater {
                        model: brief.items
                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            width: col.width
                            height: 30
                            radius: 8
                            color: hover.containsMouse && row.modelData.url ? Qt.alpha(Theme.surface0, 0.7) : "transparent"
                            Text {
                                x: 8
                                width: parent.width - 16
                                anchors.verticalCenter: parent.verticalCenter
                                text: (row.modelData.icon ?? "•") + "  " + row.modelData.text
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: row.modelData.url ? Theme.text : Theme.subtext0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                            }
                            MouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: row.modelData.url ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: if (row.modelData.url) Qt.openUrlExternally(row.modelData.url)
                            }
                        }
                    }
                }

                // A failed refresh keeps the last briefing, and says so.
                Text {
                    visible: brief.error !== "" && brief.summary !== ""
                    width: parent.width
                    text: brief.error
                    elide: Text.ElideRight
                    color: Theme.red
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 2
                }
            }
        }
    }
}
