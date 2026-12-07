// Clipboard (Super+V, `qs ipc call clipboard toggle`): the cliphist history
// with image previews (scripts/clipboard-list.sh), searchable, and pinned
// snippets kept for good in ~/.local/state/quickshell/clipboard-pins.json
// (pinned images next to it), whatever happens to the history.
// Enter or a click copies; Ctrl+P pins or unpins; Delete removes.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

Scope {
    id: clip

    property bool active: false
    property var history: []        // { id, text, image }
    property var pins: []           // { text } or { image }
    property string query: ""
    property int current: 0
    readonly property string pinDir: Quickshell.env("HOME") + "/.local/state/quickshell/clipboard-pins/"

    function matches(text) {
        const words = query.toLowerCase().split(/\s+/).filter(w => w !== "");
        return words.every(w => text.toLowerCase().includes(w));
    }
    // Pinned first, then the history: { kind: "pin"|"entry", index, text, image }
    readonly property var items: pins.map((p, i) => ({ kind: "pin", index: i, text: p.text ?? "", image: p.image ?? "" }))
        .filter(p => matches(p.text || "image"))
        .concat(history.filter(h => matches(h.image ? "image " + h.text : h.text)).map(h => ({ kind: "entry", id: h.id, text: h.image ? "" : h.text, image: h.image, raw: h.text })))

    function open() {
        query = "";
        current = 0;
        list.running = true;
    }
    function copy(it) {
        active = false;
        if (it.kind === "pin") {
            if (it.image)
                Quickshell.execDetached(["sh", "-c", 'wl-copy < "$1"', "sh", it.image]);
            else
                Quickshell.execDetached(["wl-copy", "--", it.text]);
        } else {
            Quickshell.execDetached(["sh", "-c", 'printf "%s\\t\\n" "$1" | cliphist decode | wl-copy', "sh", it.id]);
        }
    }
    function remove(it) {
        if (it.kind === "pin") {
            const p = pins[it.index];
            if (p.image)
                Quickshell.execDetached(["rm", "-f", p.image]);
            pins = pins.filter((_, i) => i !== it.index);
            savePins();
        } else {
            Quickshell.execDetached(["sh", "-c", 'printf "%s\\t%s\\n" "$1" "$2" | cliphist delete', "sh", it.id, it.raw]);
            history = history.filter(h => h.id !== it.id);
        }
        current = Math.min(current, items.length - 1);
    }
    // Pinning keeps the whole entry: the history only shows a preview.
    function togglePin(it) {
        if (it.kind === "pin") {
            remove(it);
            return;
        }
        pinner.image = it.image !== "";
        pinner.command = it.image !== ""
            ? ["sh", "-c", 'mkdir -p "$2" && f="$2/$(date +%s%N).png" && printf "%s\\t\\n" "$1" | cliphist decode > "$f" && echo "$f"', "sh", it.id, pinDir]
            : ["sh", "-c", 'printf "%s\\t\\n" "$1" | cliphist decode', "sh", it.id];
        pinner.running = true;
    }
    function savePins() {
        pinFile.setText(JSON.stringify(pins, null, 1));
    }

    Process {
        id: list
        command: [Run.scripts + "clipboard-list.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    clip.history = JSON.parse(text);
                } catch (e) {
                    clip.history = [];
                }
                clip.active = true;
            }
        }
    }
    Process {
        id: pinner
        property bool image: false
        stdout: StdioCollector {
            onStreamFinished: {
                const out = pinner.image ? text.trim() : text;
                if (out.trim() === "")
                    return;
                clip.pins = [pinner.image ? { image: out } : { text: out }].concat(clip.pins);
                clip.savePins();
            }
        }
    }
    FileView {
        id: pinFile
        path: Quickshell.env("HOME") + "/.local/state/quickshell/clipboard-pins.json"
        printErrors: false
        onLoaded: {
            try {
                clip.pins = JSON.parse(text());
            } catch (e) {}
        }
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            if (clip.active)
                clip.active = false;
            else
                clip.open();
        }
    }

    LazyLoader {
        active: clip.active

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

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.35)
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                MouseArea {
                    anchors.fill: parent
                    onClicked: clip.active = false
                }
            }

            Rectangle {
                id: card
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(parent.height * 0.12)
                width: Math.min(720, parent.width - 80)
                height: Math.min(parent.height * 0.76, field.height + 36 + Math.max(view.contentHeight, 60) + hints.height)
                radius: Theme.radius
                color: Theme.base
                border.color: Theme.surface1
                border.width: 1
                clip: true
                opacity: 0
                scale: 0.96
                Component.onCompleted: {
                    opacity = 1;
                    scale = 1;
                }
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                MouseArea {
                    anchors.fill: parent
                }

                Rectangle {
                    id: field
                    x: 12
                    y: 12
                    width: card.width - 24
                    height: 40
                    radius: Theme.radius - 4
                    color: Theme.surface0
                    Text {
                        id: glyph
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{f014c}"
                        color: Theme.mauve
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 5
                    }
                    TextInput {
                        id: input
                        anchors.left: glyph.right
                        anchors.leftMargin: 12
                        anchors.right: count.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        focus: true
                        clip: true
                        color: Theme.text
                        selectionColor: Theme.surface2
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 2
                        onTextChanged: {
                            clip.query = text;
                            clip.current = 0;
                        }
                        Text {
                            visible: input.text === ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Search the clipboard…"
                            color: Theme.overlay0
                            font: input.font
                        }
                        Keys.onPressed: event => {
                            const k = event.key;
                            const it = clip.items[clip.current];
                            if (k === Qt.Key_Escape)
                                clip.active = false;
                            else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && it)
                                clip.copy(it);
                            else if (k === Qt.Key_Down || k === Qt.Key_Tab)
                                clip.current = Math.min(clip.current + 1, clip.items.length - 1);
                            else if (k === Qt.Key_Up || k === Qt.Key_Backtab)
                                clip.current = Math.max(clip.current - 1, 0);
                            else if (k === Qt.Key_P && (event.modifiers & Qt.ControlModifier) && it)
                                clip.togglePin(it);
                            else if (k === Qt.Key_Delete && it)
                                clip.remove(it);
                            else
                                return;
                            event.accepted = true;
                        }
                    }
                    Text {
                        id: count
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: clip.pins.length + " pinned · " + clip.history.length
                        color: Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }
                }

                ListView {
                    id: view
                    x: 12
                    y: field.y + field.height + 10
                    width: card.width - 24
                    height: card.height - y - hints.height - 12
                    clip: true
                    spacing: 2
                    model: clip.items
                    currentIndex: clip.current
                    highlightMoveDuration: 0
                    boundsBehavior: Flickable.StopAtBounds
                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                    delegate: MouseArea {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property var it: modelData
                        readonly property bool sel: clip.current === index
                        width: ListView.view.width
                        height: it.image ? 104 : Math.min(body.implicitHeight, 58) + 18
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: clip.current = index
                        onClicked: clip.copy(it)

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radius - 4
                            color: row.sel ? Theme.surface1 : row.it.kind === "pin" ? Qt.alpha(Theme.mauve, 0.08) : "transparent"
                        }
                        Text {
                            id: kind
                            x: 10
                            y: 9
                            text: row.it.kind === "pin" ? "\u{f0403}" : row.it.image ? "\u{f02e9}" : "\u{f0219}"
                            color: row.it.kind === "pin" ? Theme.mauve : Theme.overlay0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 2
                        }
                        ClippingRectangle {
                            visible: row.it.image !== ""
                            x: 40
                            y: 8
                            width: Math.min(160, preview.implicitWidth * 88 / Math.max(1, preview.implicitHeight))
                            height: 88
                            radius: 6
                            color: Theme.surface0
                            Image {
                                id: preview
                                anchors.fill: parent
                                source: row.it.image ? "file://" + row.it.image : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                            }
                        }
                        Text {
                            id: body
                            visible: row.it.image === ""
                            x: 40
                            y: 9
                            width: parent.width - 40 - actions.width - 16
                            text: row.it.text.replace(/\s+$/, "")
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            color: row.sel ? Theme.text : Theme.subtext0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                        }
                        Row {
                            id: actions
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            y: 6
                            opacity: row.containsMouse || row.sel ? 1 : 0
                            BarButton {
                                text: row.it.kind === "pin" ? "\u{f0931}" : "\u{f0403}"
                                color: Theme.mauve
                                implicitHeight: 24
                                tooltip: row.it.kind === "pin" ? "Unpin (Ctrl+P)" : "Pin (Ctrl+P)"
                                onLeftClicked: clip.togglePin(row.it)
                            }
                            BarButton {
                                text: "\u{f0156}"
                                color: Theme.overlay0
                                implicitHeight: 24
                                tooltip: "Delete (Del)"
                                onLeftClicked: clip.remove(row.it)
                            }
                        }
                    }
                }

                Text {
                    id: hints
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 8
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: clip.items.length === 0 ? "Nothing here yet: copy something." : "Enter copy  ·  Ctrl+P pin  ·  Del delete  ·  Esc close"
                    color: Theme.overlay0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 2
                }
            }
        }
    }
}
