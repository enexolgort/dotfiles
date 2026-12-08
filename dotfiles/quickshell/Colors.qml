// Colour picker (Super+Shift+C, `qs ipc call colors pick`): hyprpicker takes a
// colour from the screen, its hex is copied, and this panel opens on it with
// other formats to copy, the last 24 picks
// (~/.local/state/quickshell/colors.json) and the current theme's palette.
// `qs ipc call colors toggle` opens it without picking.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: picker

    property bool active: false
    property var history: []        // "#rrggbb", newest first
    property string current: ""
    property string copied: ""
    readonly property var palette: ["base", "mantle", "crust", "surface0", "surface1", "surface2", "overlay0", "subtext0", "text",
        "rosewater", "pink", "mauve", "red", "peach", "yellow", "green", "teal", "sapphire", "blue", "lavender"]

    function hex(c) {
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }
    function formats(h) {
        const c = Qt.color(h);
        const r = Math.round(c.r * 255), g = Math.round(c.g * 255), b = Math.round(c.b * 255);
        const hue = Math.round(Math.max(0, c.hslHue) * 360), sat = Math.round(c.hslSaturation * 100), lig = Math.round(c.hslLightness * 100);
        return [
            { label: "HEX", value: h },
            { label: "RGB", value: "rgb(" + r + ", " + g + ", " + b + ")" },
            { label: "HSL", value: "hsl(" + hue + ", " + sat + "%, " + lig + "%)" },
            { label: "QML", value: "Qt.rgba(" + (r / 255).toFixed(3) + ", " + (g / 255).toFixed(3) + ", " + (b / 255).toFixed(3) + ", 1)" }
        ];
    }
    function copy(text) {
        Quickshell.execDetached(["wl-copy", text]);
        copied = text;
    }
    function add(h) {
        current = h;
        history = [h].concat(history.filter(x => x !== h)).slice(0, 24);
        file.setText(JSON.stringify(history));
    }
    function pick() {
        active = false;
        delay.restart();
    }

    // Lets the panel leave the screen before hyprpicker freezes it.
    Timer {
        id: delay
        interval: 200
        onTriggered: grab.running = true
    }
    Process {
        id: grab
        command: ["hyprpicker", "--format=hex", "--no-fancy", "--quiet", "--render-inactive"]
        stdout: StdioCollector {
            onStreamFinished: {
                const h = text.trim().toLowerCase();
                if (!/^#[0-9a-f]{6}$/.test(h))
                    return;
                picker.add(h);
                picker.copy(h);
                picker.active = true;
            }
        }
    }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/quickshell/colors.json"
        printErrors: false
        onLoaded: {
            try {
                picker.history = JSON.parse(text());
                picker.current = picker.history[0] ?? "";
            } catch (e) {}
        }
    }

    IpcHandler {
        target: "colors"
        function pick(): void {
            picker.pick();
        }
        function toggle(): void {
            picker.copied = "";
            picker.active = !picker.active;
        }
    }

    component Swatch: MouseArea {
        id: sw
        required property color swatch
        property string tip: ""
        property bool selected: false
        width: 26
        height: 26
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent
            radius: 7
            color: sw.swatch
            border.width: sw.selected ? 2 : 1
            border.color: sw.selected ? Theme.text : Qt.alpha(Theme.text, 0.15)
            scale: sw.containsMouse ? 1.12 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
        }
    }

    LazyLoader {
        active: picker.active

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
                onClicked: picker.active = false
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: 460
                height: col.implicitHeight + 32
                radius: Theme.radius
                color: Theme.base
                border.width: 1
                border.color: Theme.mauve
                focus: true
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape)
                        picker.active = false;
                    else if (event.key === Qt.Key_P || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        picker.pick();
                    else
                        return;
                    event.accepted = true;
                }
                MouseArea {
                    anchors.fill: parent
                }

                Column {
                    id: col
                    x: 16
                    y: 16
                    width: parent.width - 32
                    spacing: 12

                    // The colour, and its formats.
                    Row {
                        spacing: 14
                        Rectangle {
                            width: 112
                            height: 112
                            radius: Theme.radius - 2
                            color: picker.current || Theme.surface0
                            border.width: 1
                            border.color: Qt.alpha(Theme.text, 0.15)
                            Text {
                                visible: picker.current === ""
                                anchors.centerIn: parent
                                text: "\u{f0485}"
                                color: Theme.overlay0
                                font.family: Theme.font
                                font.pixelSize: 36
                            }
                        }
                        Column {
                            width: col.width - 112 - 14
                            spacing: 4
                            Repeater {
                                model: picker.current ? picker.formats(picker.current) : []
                                delegate: MouseArea {
                                    id: fmt
                                    required property var modelData
                                    width: parent.width
                                    height: 24
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: picker.copy(modelData.value)
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 6
                                        color: fmt.containsMouse ? Theme.surface0 : "transparent"
                                    }
                                    Text {
                                        x: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 36
                                        text: fmt.modelData.label
                                        color: Theme.overlay0
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize - 3
                                        font.bold: true
                                    }
                                    Text {
                                        x: 48
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 48 - 20
                                        elide: Text.ElideRight
                                        text: fmt.modelData.value
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize - 1
                                    }
                                    Text {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: picker.copied === fmt.modelData.value ? "\u{f012c}" : "\u{f018f}"
                                        visible: fmt.containsMouse || picker.copied === fmt.modelData.value
                                        color: picker.copied === fmt.modelData.value ? Theme.green : Theme.overlay0
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize - 1
                                    }
                                }
                            }
                            Text {
                                visible: picker.current === ""
                                width: parent.width
                                wrapMode: Text.Wrap
                                text: "Nothing picked yet: P or Enter takes a colour from the screen."
                                color: Theme.overlay0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 1
                            }
                        }
                    }

                    BarButton {
                        text: "\u{f0485}  Pick from the screen  (P)"
                        color: Theme.crust
                        background: Theme.mauve
                        onLeftClicked: picker.pick()
                    }

                    Text {
                        visible: picker.history.length > 0
                        text: "RECENT"
                        color: Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                        font.bold: true
                        font.letterSpacing: 2
                    }
                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: picker.history
                            delegate: Swatch {
                                required property string modelData
                                swatch: modelData
                                selected: picker.current === modelData
                                onClicked: {
                                    picker.current = modelData;
                                    picker.copy(modelData);
                                }
                            }
                        }
                    }

                    Text {
                        text: "THEME"
                        color: Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                        font.bold: true
                        font.letterSpacing: 2
                    }
                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: picker.palette
                            delegate: Swatch {
                                required property string modelData
                                swatch: Theme[modelData]
                                selected: picker.current === picker.hex(Theme[modelData])
                                onClicked: {
                                    picker.current = picker.hex(Theme[modelData]);
                                    picker.copy(picker.current);
                                }
                            }
                        }
                    }
                    Text {
                        text: picker.copied ? "Copied: " + picker.copied : "Click a colour or a format to copy it."
                        color: picker.copied ? Theme.green : Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
            }
        }
    }
}
