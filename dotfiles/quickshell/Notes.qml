// Sticky notes on the wallpaper, frosted like the clock (Desk.qml; the blur
// is a layer rule in hypr/rules.lua). Super+J (`qs ipc call notes add`) adds
// one; drag its top strip to move it, its corner to resize it, click it to
// edit, and use the dot to change its colour. Saved in
// ~/.local/state/quickshell/notes.json.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    property var notes: []          // { id, text, x, y, w, h, color, screen }
    property string editing: ""     // the id being edited
    readonly property var colors: ["yellow", "peach", "green", "teal", "blue", "mauve", "pink"]

    function find(id) {
        return notes.find(n => n.id === id);
    }
    function update(id, changes) {
        notes = notes.map(n => n.id === id ? Object.assign({}, n, changes) : n);
        save.restart();
    }
    function add() {
        const screen = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
        const k = notes.filter(n => n.screen === screen).length;
        const n = { id: String(Date.now()), text: "", x: 0.62 + (k % 4) * 0.02, y: 0.12 + (k % 4) * 0.04, w: 260, h: 200,
            color: colors[notes.length % colors.length], screen };
        notes = notes.concat([n]);
        editing = n.id;
        save.restart();
    }
    function remove(id) {
        notes = notes.filter(n => n.id !== id);
        if (editing === id)
            editing = "";
        save.restart();
    }
    function tint(c) {
        return Theme[c] ?? Theme.yellow;
    }
    // A note whose screen is gone shows on the first one.
    function screenOf(n) {
        return Quickshell.screens.some(s => s.name === n.screen) ? n.screen : Quickshell.screens[0]?.name;
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/quickshell/notes.json"
        printErrors: false
        onLoaded: {
            try {
                root.notes = JSON.parse(text());
            } catch (e) {}
        }
    }
    Timer {
        id: save
        interval: 400
        onTriggered: file.setText(JSON.stringify(root.notes, null, 1))
    }

    IpcHandler {
        target: "notes"
        function add(): void {
            root.add();
        }
    }

    // A note's face, on the desk and in the editor.
    component Card: Rectangle {
        id: card
        required property var note
        readonly property color tone: root.tint(note?.color)
        radius: 16
        color: Qt.tint(Qt.alpha(Theme.base, 0.6), Qt.alpha(tone, 0.3))
        border.width: 1
        border.color: Qt.alpha(tone, 0.7)
        // Light catching the top edge, as on the clock's pane.
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.18) }
                GradientStop { position: 0.3; color: Qt.rgba(1, 1, 1, 0.03) }
                GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        // The strip you drag it by.
        Rectangle {
            x: (parent.width - width) / 2
            y: 7
            width: 36
            height: 4
            radius: 2
            color: Qt.alpha(card.tone, 0.8)
        }
    }

    // --- On the wallpaper.
    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: desk
                required property var modelData
                readonly property var mine: root.notes.filter(n => root.screenOf(n) === modelData.name)
                readonly property var workspace: Hyprland.monitorFor(modelData)?.activeWorkspace ?? null
                readonly property bool fullscreen: workspace?.hasFullscreen ?? false
                screen: modelData
                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Bottom
                WlrLayershell.namespace: "quickshell-notes"
                color: "transparent"
                visible: mine.length > 0 && !fullscreen
                // Only the notes take clicks; the rest of the desktop stays clickable.
                mask: Region {
                    regions: holes.instances
                }
                Variants {
                    id: holes
                    model: [...Array(rep.count).keys()]
                    Region {
                        required property int modelData
                        item: (rep.count, rep.itemAt(modelData))
                    }
                }

                Repeater {
                    id: rep
                    model: desk.mine
                    delegate: Item {
                        id: note
                        required property var modelData
                        readonly property var n: modelData
                        x: Math.round(n.x * desk.width)
                        y: Math.round(n.y * desk.height)
                        width: n.w
                        height: n.h
                        visible: root.editing !== n.id

                        Card {
                            anchors.fill: parent
                            note: note.n
                        }
                        Text {
                            x: 16
                            y: 22
                            width: parent.width - 32
                            height: parent.height - 38
                            text: note.n.text || "Empty note"
                            textFormat: Text.MarkdownText
                            wrapMode: Text.Wrap
                            elide: Text.ElideRight
                            clip: true
                            color: note.n.text ? Theme.text : Theme.overlay0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 1
                        }

                        // Click: edit. Drag the top strip: move.
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.editing = note.n.id
                        }
                        MouseArea {
                            width: parent.width
                            height: 22
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            property point start
                            property point origin
                            onPressed: mouse => {
                                start = mapToItem(null, mouse.x, mouse.y);
                                origin = Qt.point(note.x, note.y);
                            }
                            onPositionChanged: mouse => {
                                const p = mapToItem(null, mouse.x, mouse.y);
                                note.x = Math.max(0, Math.min(desk.width - note.width, origin.x + p.x - start.x));
                                note.y = Math.max(0, Math.min(desk.height - note.height, origin.y + p.y - start.y));
                            }
                            onReleased: root.update(note.n.id, { x: note.x / desk.width, y: note.y / desk.height })
                        }
                        // Bottom-right corner: resize.
                        MouseArea {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            width: 18
                            height: 18
                            cursorShape: Qt.SizeFDiagCursor
                            property point start
                            property size origin
                            onPressed: mouse => {
                                start = mapToItem(null, mouse.x, mouse.y);
                                origin = Qt.size(note.width, note.height);
                            }
                            onPositionChanged: mouse => {
                                const p = mapToItem(null, mouse.x, mouse.y);
                                note.width = Math.max(160, origin.width + p.x - start.x);
                                note.height = Math.max(100, origin.height + p.y - start.y);
                            }
                            onReleased: root.update(note.n.id, { w: note.width, h: note.height })
                            Text {
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 3
                                text: "\u{f045d}"
                                color: Qt.alpha(Theme.text, 0.35)
                                font.family: Theme.font
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }
        }
    }

    // --- The editor: the same note, on top, with the keyboard.
    LazyLoader {
        active: root.editing !== "" && root.find(root.editing) !== undefined

        PanelWindow {
            id: editor
            readonly property var n: root.find(root.editing) ?? null
            screen: Quickshell.screens.find(s => s.name === (n ? root.screenOf(n) : "")) ?? Quickshell.screens[0]
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "quickshell-notes"
            color: "transparent"

            // A note left empty goes away.
            function close() {
                const text = input.text.replace(/\s+$/, "");
                if (n && text === "")
                    root.remove(n.id);
                else if (n)
                    root.update(n.id, { text });
                root.editing = "";
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.25)
                MouseArea {
                    anchors.fill: parent
                    onClicked: editor.close()
                }
            }

            Card {
                id: face
                note: editor.n ?? {}
                x: Math.round((editor.n?.x ?? 0) * editor.width)
                y: Math.round((editor.n?.y ?? 0) * editor.height)
                width: Math.max(editor.n?.w ?? 260, 260)
                height: Math.max(editor.n?.h ?? 200, 200)
                scale: 1.04
                MouseArea {
                    anchors.fill: parent
                }

                Flickable {
                    id: flick
                    x: 16
                    y: 22
                    width: parent.width - 32
                    height: parent.height - 22 - tools.height - 14
                    contentHeight: input.implicitHeight
                    clip: true
                    TextEdit {
                        id: input
                        width: flick.width
                        text: editor.n?.text ?? ""
                        wrapMode: TextEdit.Wrap
                        focus: true
                        color: Theme.text
                        selectionColor: Qt.alpha(face.tone, 0.5)
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 1
                        Component.onCompleted: cursorPosition = text.length
                        onCursorRectangleChanged: {
                            if (cursorRectangle.y < flick.contentY)
                                flick.contentY = cursorRectangle.y;
                            else if (cursorRectangle.y + cursorRectangle.height > flick.contentY + flick.height)
                                flick.contentY = cursorRectangle.y + cursorRectangle.height - flick.height;
                        }
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                editor.close();
                                event.accepted = true;
                            }
                        }
                        Text {
                            visible: input.text === ""
                            text: "Write something…  (Markdown works: **bold**, - lists)"
                            width: parent.width
                            wrapMode: Text.Wrap
                            color: Theme.overlay0
                            font: input.font
                        }
                    }
                }

                // Colours and delete.
                Row {
                    id: tools
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 12
                    spacing: 6
                    Repeater {
                        model: root.colors
                        delegate: MouseArea {
                            id: dot
                            required property string modelData
                            width: 16
                            height: 16
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.update(editor.n.id, { color: modelData })
                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: root.tint(dot.modelData)
                                border.width: editor.n?.color === dot.modelData ? 2 : 0
                                border.color: Theme.text
                            }
                        }
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 8
                    spacing: 2
                    BarButton {
                        implicitHeight: 24
                        text: "\u{f0a7a}"
                        color: Theme.red
                        tooltip: "Delete this note"
                        onLeftClicked: root.remove(editor.n.id)
                    }
                    BarButton {
                        implicitHeight: 24
                        text: "\u{f012c}"
                        color: Theme.green
                        tooltip: "Done (Esc)"
                        onLeftClicked: editor.close()
                    }
                }
            }
        }
    }
}
