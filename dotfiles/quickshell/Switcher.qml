// Alt+Tab: windows of every workspace, most recently used first, with live
// thumbnails. It opens on the previous window; Tab and Shift+Tab move, letting
// go of Alt (or Enter, or a click) switches, Escape cancels.
// `qs ipc call switcher next|prev`.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

Scope {
    id: sw

    property bool active: false
    property int current: 0
    // focusHistoryID: 0 is the focused window, 1 the one before...
    readonly property var windows: Hyprland.toplevels.values
        .filter(t => t.wayland && t.lastIpcObject?.mapped !== false)
        .sort((a, b) => (a.lastIpcObject?.focusHistoryID ?? 999) - (b.lastIpcObject?.focusHistoryID ?? 999))

    function step(d) {
        if (!active) {
            Hyprland.refreshToplevels();
            current = windows.length > 1 ? (d > 0 ? 1 : windows.length - 1) : 0;
            active = true;
            return;
        }
        const n = windows.length;
        if (n > 0)
            current = (current + d + n) % n;
    }
    function commit() {
        const t = windows[current];
        active = false;
        if (t?.wayland)
            t.wayland.activate();
    }

    IpcHandler {
        target: "switcher"
        function next(): void {
            sw.step(1);
        }
        function prev(): void {
            sw.step(-1);
        }
    }

    LazyLoader {
        active: sw.active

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
            WlrLayershell.namespace: "quickshell-menu"
            color: "transparent"

            readonly property real tileW: Math.min(300, (width - 120) / Math.max(1, Math.min(sw.windows.length, 6)) - 12)

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.3)
                MouseArea {
                    anchors.fill: parent
                    onClicked: sw.active = false
                }
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: Math.min(parent.width - 60, flow.implicitWidth + 28)
                height: flow.implicitHeight + 28
                radius: Theme.radius + 4
                color: Theme.base
                border.width: 1
                border.color: Theme.surface1
                focus: true
                Keys.onPressed: event => {
                    const k = event.key;
                    if (k === Qt.Key_Escape)
                        sw.active = false;
                    else if (k === Qt.Key_Tab || k === Qt.Key_Right || k === Qt.Key_Down)
                        sw.step(1);
                    else if (k === Qt.Key_Backtab || k === Qt.Key_Left || k === Qt.Key_Up)
                        sw.step(-1);
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
                        sw.commit();
                    else
                        return;
                    event.accepted = true;
                }
                Keys.onReleased: event => {
                    if (event.key === Qt.Key_Alt || event.key === Qt.Key_Meta) {
                        sw.commit();
                        event.accepted = true;
                    }
                }

                Text {
                    visible: sw.windows.length === 0
                    anchors.centerIn: parent
                    text: "No windows open."
                    color: Theme.overlay0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }

                Flow {
                    id: flow
                    x: 14
                    y: 14
                    width: Math.min(card.parent.width - 88, sw.windows.length * (win.tileW + 12))
                    spacing: 12
                    Repeater {
                        model: sw.windows
                        delegate: MouseArea {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property var t: modelData
                            readonly property var ipc: t.lastIpcObject ?? {}
                            readonly property bool sel: sw.current === index
                            readonly property real ratio: (ipc.size?.[1] ?? 9) / Math.max(1, ipc.size?.[0] ?? 16)
                            width: win.tileW
                            height: win.tileW * Math.min(0.75, Math.max(0.45, ratio)) + 40
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: sw.current = index
                            onClicked: sw.commit()

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radius
                                color: tile.sel ? Qt.alpha(Theme.mauve, 0.18) : "transparent"
                                border.width: tile.sel ? 2 : 0
                                border.color: Theme.mauve
                            }
                            ClippingRectangle {
                                id: shot
                                x: 6
                                y: 6
                                width: parent.width - 12
                                height: parent.height - 40
                                radius: Theme.radius - 4
                                color: Theme.surface0
                                ScreencopyView {
                                    anchors.fill: parent
                                    captureSource: tile.t.wayland
                                    live: true
                                }
                            }
                            Row {
                                x: 8
                                anchors.top: shot.bottom
                                anchors.topMargin: 7
                                width: parent.width - 16
                                spacing: 6
                                IconImage {
                                    id: icon
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitSize: 18
                                    source: Quickshell.iconPath(DesktopEntries.heuristicLookup(tile.ipc.class ?? "")?.icon ?? (tile.ipc.class ?? "").toLowerCase(), "application-x-executable")
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - icon.width - ws.width - 12
                                    elide: Text.ElideRight
                                    text: tile.t.title || tile.ipc.class || "Window"
                                    color: tile.sel ? Theme.text : Theme.subtext0
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize - 1
                                    font.bold: tile.sel
                                }
                                Text {
                                    id: ws
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tile.t.workspace?.name ?? ""
                                    color: Theme.overlay0
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize - 2
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
