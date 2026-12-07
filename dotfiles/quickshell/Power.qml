// Power menu (replaces wlogout), after quickshell-examples' wlogout: a
// full-screen overlay with one tile per action and a key for each.
// hypr/scripts/power-menu.sh toggles it.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: power

    property bool active: false
    property int current: 0
    property string uptime: ""

    readonly property var actions: [
        { label: "Lock", key: "L", glyph: "\u{f033e}", color: Theme.blue, cmd: Run.hyprScripts + "lock.sh" },
        { label: "Sign out", key: "E", glyph: "\u{f0343}", color: Theme.teal, cmd: "uwsm stop || hyprctl dispatch 'hl.dsp.exit()'" },
        { label: "Suspend", key: "U", glyph: "\u{f0904}", color: Theme.lavender, cmd: "systemctl suspend" },
        { label: "Hibernate", key: "H", glyph: "\u{f0717}", color: Theme.sapphire, cmd: "systemctl hibernate" },
        { label: "Restart", key: "R", glyph: "\u{f0709}", color: Theme.peach, cmd: "systemctl reboot" },
        { label: "Shut down", key: "S", glyph: "\u{f0425}", color: Theme.red, cmd: "systemctl poweroff" }
    ]

    function open() {
        current = 0;
        uptimeProc.running = true;
        active = true;
    }

    // Close first, so the lock screen or logout doesn't find the overlay.
    function run(i) {
        active = false;
        Run.sh(actions[i].cmd);
    }

    IpcHandler {
        target: "power"
        function toggle(): void {
            if (power.active)
                power.active = false;
            else
                power.open();
        }
    }

    Process {
        id: uptimeProc
        command: ["cat", "/proc/uptime"]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = Math.floor(parseFloat(text));
                const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
                power.uptime = "Up " + (h > 0 ? h + (h === 1 ? " hour " : " hours ") : "") + m + " min";
            }
        }
    }

    LazyLoader {
        active: power.active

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
            WlrLayershell.namespace: "quickshell-power"
            color: "transparent"

            contentItem {
                focus: true
                Keys.onPressed: event => {
                    const k = event.key;
                    const n = power.actions.length;
                    if (k === Qt.Key_Escape || k === Qt.Key_C)
                        power.active = false;
                    else if (k === Qt.Key_Left || k === Qt.Key_Backtab)
                        power.current = (power.current + n - 1) % n;
                    else if (k === Qt.Key_Right || k === Qt.Key_Tab)
                        power.current = (power.current + 1) % n;
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
                        power.run(power.current);
                    else {
                        const i = power.actions.findIndex(a => event.text.toUpperCase() === a.key);
                        if (i < 0)
                            return;
                        power.run(i);
                    }
                    event.accepted = true;
                }
            }

            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: Qt.alpha(Theme.crust, 0.82)
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.anim
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: power.active = false
                }

                Row {
                    id: tiles
                    anchors.centerIn: parent
                    spacing: 18
                    scale: 0.94 + 0.06 * backdrop.opacity

                    Repeater {
                        model: power.actions

                        delegate: Rectangle {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property bool current: power.current === index
                            width: Math.min(170, (backdrop.width - 200) / power.actions.length)
                            height: width
                            radius: Theme.radius + 6
                            color: current ? Theme.surface0 : Theme.base
                            border.color: current ? modelData.color : Theme.surface1
                            border.width: current ? 2 : 1
                            Behavior on color {
                                ColorAnimation {
                                    duration: 120
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top
                                anchors.topMargin: parent.height * 0.18
                                text: tile.modelData.glyph
                                color: tile.modelData.color
                                font.family: Theme.font
                                font.pixelSize: parent.height * 0.3
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: parent.height * 0.12
                                text: tile.modelData.label + "  <font color=\"" + Theme.overlay0 + "\">" + tile.modelData.key + "</font>"
                                textFormat: Text.StyledText
                                color: tile.current ? Theme.text : Theme.subtext0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + 1
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onPositionChanged: power.current = tile.index
                                onClicked: power.run(tile.index)
                            }
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: tiles.bottom
                    anchors.topMargin: 36
                    text: power.uptime + "  ·  Esc to cancel"
                    color: Theme.subtext0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 1
                }
            }
        }
    }
}
