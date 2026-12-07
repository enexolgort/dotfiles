// Wallpaper carousel (Super+W, hypr/scripts/wallpaper-menu.sh), like the theme
// one: a card per image in ~/Pictures/Wallpapers, and the selected one fills
// the screen behind them as a preview. Enter applies it (wallpaper-menu.sh --set).
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: picker

    property bool active: false
    property var walls: []   // { path, thumb, name }
    property string current: ""
    property int index: 0
    readonly property var sel: walls[index] ?? null
    readonly property string script: Run.hyprScripts + "wallpaper-menu.sh"

    function toggle() {
        if (active) {
            active = false;
            return;
        }
        loader.running = true;
    }
    function apply() {
        if (!sel)
            return;
        active = false;
        Quickshell.execDetached([script, "--set", sel.path]);
    }

    function parse(text) {
        const list = [];
        for (const line of text.split("\n")) {
            if (line.startsWith("@current ")) {
                current = line.slice(9).trim();
            } else if (line.includes("\t")) {
                const [path, thumb] = line.split("\t");
                list.push({ path, thumb, name: path.split("/").pop().replace(/\.[^.]+$/, "") });
            }
        }
        walls = list;
        index = Math.max(0, list.findIndex(w => w.path === current));
        active = list.length > 0;
    }

    IpcHandler {
        target: "wallpapers"
        function toggle(): void {
            picker.toggle();
        }
    }

    Process {
        id: loader
        command: [picker.script, "--list"]
        stdout: StdioCollector {
            onStreamFinished: picker.parse(text)
        }
    }

    LazyLoader {
        active: picker.active

        PanelWindow {
            id: win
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
            WlrLayershell.namespace: "quickshell-wallpapers"
            color: "transparent"

            // Preview: the thumbnail at once, the full image over it once decoded.
            Item {
                id: preview
                anchors.fill: parent
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }

                Image {
                    anchors.fill: parent
                    source: picker.sel ? "file://" + picker.sel.thumb : ""
                    fillMode: Image.PreserveAspectCrop
                }
                Image {
                    id: full
                    anchors.fill: parent
                    source: picker.sel ? "file://" + picker.sel.path : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: win.width
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 250 } }
                }
                // Darker at the bottom, where the cards sit.
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0) }
                        GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.15) }
                        GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.7) }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: picker.active = false
                }
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => {
                    const k = event.key;
                    if (k === Qt.Key_Escape)
                        picker.active = false;
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
                        picker.apply();
                    else if (k === Qt.Key_Right || k === Qt.Key_Tab || k === Qt.Key_L)
                        list.incrementCurrentIndex();
                    else if (k === Qt.Key_Left || k === Qt.Key_Backtab || k === Qt.Key_H)
                        list.decrementCurrentIndex();
                    else if (k === Qt.Key_Home)
                        list.currentIndex = 0;
                    else if (k === Qt.Key_End)
                        list.currentIndex = list.count - 1;
                    else
                        return;
                    event.accepted = true;
                }

                ListView {
                    id: list
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: hint.top
                    anchors.bottomMargin: 30
                    height: 300
                    orientation: ListView.Horizontal
                    model: picker.walls
                    currentIndex: picker.index
                    onCurrentIndexChanged: picker.index = currentIndex
                    spacing: 24
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    preferredHighlightBegin: width / 2 - 180
                    preferredHighlightEnd: width / 2 + 180
                    highlightMoveDuration: 260
                    keyNavigationWraps: true

                    // Scroll to move.
                    WheelHandler {
                        onWheel: event => event.angleDelta.y > 0 || event.angleDelta.x > 0 ? list.decrementCurrentIndex() : list.incrementCurrentIndex()
                    }

                    delegate: Item {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool isSel: ListView.isCurrentItem
                        width: 360
                        height: 300
                        scale: isSel ? 1 : 0.78
                        opacity: isSel ? 1 : 0.6
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        Behavior on opacity { NumberAnimation { duration: 260 } }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (card.isSel)
                                    picker.apply();
                                else
                                    list.currentIndex = card.index;
                            }
                        }

                        // Glow under the selected card.
                        Rectangle {
                            anchors.fill: frame
                            anchors.margins: -6
                            radius: 20
                            color: "transparent"
                            border.width: 6
                            border.color: Qt.alpha(Theme.mauve, 0.35)
                            visible: card.isSel
                        }

                        ClippingRectangle {
                            id: frame
                            width: parent.width
                            height: 225
                            radius: 14
                            color: Theme.surface0
                            border.width: card.isSel ? 3 : 0
                            border.color: Theme.mauve
                            Image {
                                anchors.fill: parent
                                source: "file://" + card.modelData.thumb
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: frame.bottom
                            anchors.topMargin: 16
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                            text: card.modelData.name
                            color: "white"
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.6)
                            font.family: Theme.font
                            font.pixelSize: 17
                            font.bold: card.isSel
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: frame.bottom
                            anchors.topMargin: 44
                            visible: card.modelData.path === picker.current
                            text: "CURRENT"
                            color: Theme.mauve
                            font.family: Theme.font
                            font.pixelSize: 11
                            font.letterSpacing: 3
                            font.bold: true
                        }
                    }
                }

                Text {
                    id: hint
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 40
                    text: (picker.index + 1) + " / " + picker.walls.length + "      ←  →  or scroll  choose     Enter  apply     Esc  cancel"
                    color: Qt.rgba(1, 1, 1, 0.75)
                    font.family: Theme.font
                    font.pixelSize: 12
                }
            }
        }
    }
}
