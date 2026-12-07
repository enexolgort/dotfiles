// Screenshot and recording studio (scripts/studio.sh). Print opens the
// toolbar: region, window or screen; screenshot or record, with or without the
// mic. A shot is copied at once; then a card in the corner offers Annotate
// (satty), Upload (to mnemosyne's share, the link copied), the folder, Delete.
// IPC: `qs ipc call studio toggle|shot <mode>|record <mode>|stop`.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: studio

    property bool active: false             // the toolbar
    property string mode: "region"          // region | window | screen
    property bool mic: false
    property bool recording: false
    property real recStart: 0
    property var last: null                 // { file, video }
    property string status: ""
    property int version: 0                 // bumps the preview after an edit
    readonly property var modes: [
        { id: "region", icon: "\u{f0a64}", label: "Region" },
        { id: "window", icon: "\u{f05b6}", label: "Window" },
        { id: "screen", icon: "\u{f0379}", label: "Screen" }
    ]
    readonly property string script: Run.scripts + "studio.sh"

    function shot(m) {
        mode = m;
        active = false;
        // Let the toolbar fade out of the picture first.
        delay.action = "shot";
        delay.restart();
    }
    function record(m) {
        if (recording) {
            stop();
            return;
        }
        mode = m;
        active = false;
        delay.action = "record";
        delay.restart();
    }
    function stop() {
        Quickshell.execDetached([script, "stop"]);
    }
    function show(file, video) {
        last = { file, video };
        version++;
        status = video ? "Saved in ~/Videos/Recordings" : "Copied to the clipboard";
        hide.restart();
    }

    Timer {
        id: delay
        property string action
        interval: 250
        onTriggered: {
            if (action === "shot") {
                shooter.command = [studio.script, "shot", studio.mode];
                shooter.running = true;
            } else {
                recorder.command = [studio.script, "record", studio.mode].concat(studio.mic ? ["mic"] : []);
                recorder.running = true;
            }
        }
    }
    Process {
        id: shooter
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim();
                if (f === "")
                    return;
                Quickshell.execDetached(["sh", "-c", 'wl-copy --type image/png < "$1"', "sh", f]);
                studio.show(f, false);
            }
        }
    }
    Process {
        id: recorder
        stdout: SplitParser {
            onRead: line => {
                if (line === "recording") {
                    studio.recording = true;
                    studio.recStart = Date.now();
                } else if (line !== "") {
                    studio.show(line, true);
                }
            }
        }
        onExited: studio.recording = false
    }
    Process {
        id: annotator
        onExited: {
            studio.version++;
            studio.status = "Annotated and copied";
            hide.restart();
        }
    }
    Process {
        id: uploader
        stdout: StdioCollector {
            onStreamFinished: {
                const url = text.trim();
                if (url === "") {
                    studio.status = "Upload failed: is mnemosyne's share on?";
                } else {
                    Quickshell.execDetached(["wl-copy", url]);
                    studio.status = "Link copied: " + url;
                }
                hide.restart();
            }
        }
    }
    Timer {
        id: hide
        interval: 10000
        onTriggered: if (!annotator.running && !uploader.running) studio.last = null
    }

    IpcHandler {
        target: "studio"
        function toggle(): void {
            if (studio.recording)
                studio.stop();
            else
                studio.active = !studio.active;
        }
        function shot(mode: string): void {
            studio.shot(mode);
        }
        function record(mode: string): void {
            studio.record(mode);
        }
        function stop(): void {
            studio.stop();
        }
    }

    component Chip: MouseArea {
        id: chip
        property string icon
        property string label
        property string key
        property bool on: false
        property color accent: Theme.mauve
        width: col.implicitWidth + 28
        height: 64
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius - 4
            color: chip.on ? chip.accent : chip.containsMouse ? Theme.surface1 : Theme.surface0
            Behavior on color { ColorAnimation { duration: Theme.anim } }
        }
        Column {
            id: col
            anchors.centerIn: parent
            spacing: 2
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: chip.icon
                color: chip.on ? Theme.crust : Theme.text
                font.family: Theme.font
                font.pixelSize: 22
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: chip.label + (chip.key ? "  " + chip.key : "")
                color: chip.on ? Theme.crust : Theme.subtext0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 2
            }
        }
    }

    // --- The toolbar.
    LazyLoader {
        active: studio.active

        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "quickshell-menu"
            color: "transparent"

            MouseArea {
                anchors.fill: parent
                onClicked: studio.active = false
            }

            Rectangle {
                id: bar
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(parent.height * 0.08)
                width: row.implicitWidth + 24
                height: row.implicitHeight + 24
                radius: Theme.radius + 4
                color: Theme.base
                border.width: 1
                border.color: Theme.mauve
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                focus: true
                Keys.onPressed: event => {
                    const k = event.key;
                    if (k === Qt.Key_Escape)
                        studio.active = false;
                    else if (k === Qt.Key_1 || k === Qt.Key_Ampersand)
                        studio.mode = "region";
                    else if (k === Qt.Key_2 || k === Qt.Key_Eacute)
                        studio.mode = "window";
                    else if (k === Qt.Key_3 || k === Qt.Key_QuoteDbl)
                        studio.mode = "screen";
                    else if (k === Qt.Key_M)
                        studio.mic = !studio.mic;
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
                        studio.shot(studio.mode);
                    else if (k === Qt.Key_R)
                        studio.record(studio.mode);
                    else
                        return;
                    event.accepted = true;
                }
                MouseArea {
                    anchors.fill: parent
                }

                Row {
                    id: row
                    anchors.centerIn: parent
                    spacing: 6
                    Repeater {
                        model: studio.modes
                        delegate: Chip {
                            required property var modelData
                            required property int index
                            icon: modelData.icon
                            label: modelData.label
                            key: String(index + 1)
                            on: studio.mode === modelData.id
                            onClicked: studio.mode = modelData.id
                        }
                    }
                    Rectangle {
                        width: 1
                        height: 44
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.surface1
                    }
                    Chip {
                        icon: "\u{f0100}"
                        label: "Screenshot"
                        key: "⏎"
                        accent: Theme.blue
                        onClicked: studio.shot(studio.mode)
                    }
                    Chip {
                        icon: "\u{f044a}"
                        label: "Record"
                        key: "R"
                        accent: Theme.red
                        onClicked: studio.record(studio.mode)
                    }
                    Chip {
                        icon: studio.mic ? "\u{f036c}" : "\u{f036d}"
                        label: studio.mic ? "Mic on" : "Mic off"
                        key: "M"
                        on: studio.mic
                        accent: Theme.green
                        onClicked: studio.mic = !studio.mic
                    }
                }
            }
        }
    }

    // --- While recording: a pill at the top, to stop it.
    LazyLoader {
        active: studio.recording

        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors.top: true
            margins.top: 8
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-studio"
            implicitWidth: pill.width
            implicitHeight: pill.height
            color: "transparent"

            SystemClock {
                id: tick
                precision: SystemClock.Seconds
            }
            Rectangle {
                id: pill
                width: prow.implicitWidth + 20
                height: 34
                radius: 17
                color: Theme.base
                border.width: 1
                border.color: Theme.red
                Row {
                    id: prow
                    anchors.centerIn: parent
                    spacing: 10
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 10
                        height: 10
                        radius: 5
                        color: Theme.red
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.25; duration: 700 }
                            NumberAnimation { to: 1; duration: 700 }
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property int s: Math.max(0, Math.floor((tick.date - studio.recStart) / 1000))
                        text: Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") + (studio.mic ? "  \u{f036c}" : "")
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        font.features: { "tnum": 1 }
                    }
                    BarButton {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitHeight: 24
                        text: "\u{f04db}  Stop"
                        color: Theme.crust
                        background: Theme.red
                        fontScale: 0.9
                        onLeftClicked: studio.stop()
                    }
                }
            }
        }
    }

    // --- The last capture, in the corner.
    LazyLoader {
        active: studio.last !== null

        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors.bottom: true
            anchors.right: true
            margins.bottom: 24
            margins.right: 24
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-studio"
            implicitWidth: card.width
            implicitHeight: card.height
            color: "transparent"

            readonly property string file: studio.last?.file ?? ""
            readonly property bool video: studio.last?.video ?? false

            Rectangle {
                id: card
                width: 340
                height: ccol.implicitHeight + 24
                radius: Theme.radius
                color: Theme.base
                border.width: 1
                border.color: Theme.surface1
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }

                // Hovering keeps it up.
                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            hide.stop();
                        else
                            hide.restart();
                    }
                }

                Column {
                    id: ccol
                    x: 12
                    y: 12
                    width: parent.width - 24
                    spacing: 8

                    Item {
                        width: parent.width
                        height: video ? 60 : Math.min(190, width * (thumb.implicitHeight / Math.max(1, thumb.implicitWidth)))
                        readonly property bool video: studio.last?.video ?? false
                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            color: Theme.surface0
                        }
                        Image {
                            id: thumb
                            visible: !parent.video
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectFit
                            source: parent.video || !studio.last ? "" : "file://" + studio.last.file + "?v=" + studio.version
                            sourceSize.width: 640
                            cache: false
                            asynchronous: true
                        }
                        Text {
                            visible: parent.video
                            anchors.centerIn: parent
                            text: "\u{f0381}  " + (studio.last?.file ?? "").split("/").pop()
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["xdg-open", studio.last.file])
                        }
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideMiddle
                        text: uploader.running ? "Uploading…" : studio.status
                        color: studio.status.startsWith("Upload failed") ? Theme.red : Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                    Row {
                        spacing: 4
                        BarButton {
                            visible: !(studio.last?.video ?? true)
                            implicitHeight: 26
                            fontScale: 0.9
                            text: "\u{f03eb}  Annotate"
                            color: Theme.crust
                            background: Theme.mauve
                            onLeftClicked: {
                                hide.stop();
                                annotator.command = ["satty", "--filename", studio.last.file, "--output-filename", studio.last.file,
                                    "--copy-command", "wl-copy", "--early-exit", "--actions-on-enter", "save-to-clipboard,save-to-file,exit"];
                                annotator.running = true;
                            }
                        }
                        BarButton {
                            implicitHeight: 26
                            fontScale: 0.9
                            text: "\u{f0552}  Upload"
                            color: Theme.crust
                            background: Theme.blue
                            onLeftClicked: {
                                if (uploader.running)
                                    return;
                                hide.stop();
                                uploader.command = [studio.script, "upload", studio.last.file];
                                uploader.running = true;
                            }
                        }
                        BarButton {
                            implicitHeight: 26
                            fontScale: 0.9
                            text: "\u{f024b}"
                            color: Theme.subtext0
                            background: Theme.surface0
                            tooltip: "Show in the folder"
                            onLeftClicked: Quickshell.execDetached(["sh", "-c", 'xdg-open "$(dirname "$1")"', "sh", studio.last.file])
                        }
                        BarButton {
                            implicitHeight: 26
                            fontScale: 0.9
                            text: "\u{f0a7a}"
                            color: Theme.red
                            background: Theme.surface0
                            tooltip: "Delete it"
                            onLeftClicked: {
                                Quickshell.execDetached(["rm", "-f", studio.last.file]);
                                studio.last = null;
                            }
                        }
                        BarButton {
                            implicitHeight: 26
                            fontScale: 0.9
                            text: "\u{f0156}"
                            color: Theme.overlay0
                            tooltip: "Close"
                            onLeftClicked: studio.last = null
                        }
                    }
                }
            }
        }
    }
}
