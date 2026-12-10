// A large clock drawn on the wallpaper, under every window: one per screen,
// on a frosted glass pane (blurred by a layer rule in hypr/rules.lua), with
// the current weather (Weather.qml). The clock's colour follows the time
// of day within the current theme; both dim behind windows and stop under a
// fullscreen one. athena's owl (Owl.qml) perches on the first screen's pane.
// Clicks go through, except on the owl.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Variants {
    model: Quickshell.screens

    delegate: Component {
        PanelWindow {
            id: desk
            required property var modelData
            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "quickshell-desk"
            color: "transparent"
            mask: Region {
                item: perch.item
            }

            readonly property var workspace: Hyprland.monitorFor(modelData)?.activeWorkspace ?? null
            readonly property bool fullscreen: workspace?.hasFullscreen ?? false
            readonly property bool busy: (workspace?.toplevels?.values?.length ?? 0) > 0
            readonly property int hour: clock.date.getHours()
            // Dawn, day, dusk, night.
            readonly property color tone: hour >= 5 && hour < 10 ? Theme.peach
                : hour < 17 && hour >= 10 ? Theme.text
                : hour < 21 && hour >= 17 ? Theme.mauve : Theme.blue

            SystemClock {
                id: clock
                precision: SystemClock.Seconds
            }

            Weather {
                anchors.fill: parent
                running: !desk.fullscreen
                opacity: desk.fullscreen ? 0 : desk.busy ? 0.5 : 1
                Behavior on opacity { NumberAnimation { duration: 600 } }
            }

            Item {
                id: face
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: Math.round(desk.height * 0.07)
                anchors.bottomMargin: Math.round(desk.height * 0.09)
                width: time.implicitWidth
                height: time.implicitHeight + date.implicitHeight + 24 + (focusLine.visible ? focusLine.implicitHeight + 12 : 0)
                opacity: desk.fullscreen ? 0 : desk.busy ? 0.3 : 1
                Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }

                // Frosted glass: the tint must stay above the layer rule's
                // ignore_alpha (0.3) for Hyprland to blur behind it.
                Rectangle {
                    id: pane
                    anchors.fill: parent
                    anchors.leftMargin: -40
                    anchors.rightMargin: -40
                    anchors.topMargin: -18
                    anchors.bottomMargin: -30
                    radius: 28
                    color: Qt.alpha(Theme.base, 0.42)
                    border.width: 1
                    border.color: Qt.alpha("white", 0.28)
                    // Light catching the top edge.
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: parent.radius - 1
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.16) }
                            GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0.03) }
                            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
                        }
                    }
                }

                // Soft shadow, so it reads on any wallpaper.
                Text {
                    x: time.x + 3
                    y: time.y + 4
                    text: time.text
                    color: Qt.alpha(Theme.crust, 0.55)
                    font: time.font
                }
                Text {
                    id: time
                    text: clock.date.toLocaleTimeString(Qt.locale(), "HH:mm")
                    color: desk.tone
                    font.family: Theme.font
                    font.pixelSize: Math.round(desk.height * 0.15)
                    font.weight: Font.Thin
                    font.letterSpacing: -4
                    Behavior on color { ColorAnimation { duration: 4000 } }
                }

                // The minute filling up.
                Rectangle {
                    id: track
                    anchors.top: time.bottom
                    anchors.topMargin: 4
                    x: 8
                    width: time.width - 16
                    height: 2
                    radius: 1
                    color: Qt.alpha(desk.tone, 0.2)
                    Rectangle {
                        width: parent.width * clock.date.getSeconds() / 59
                        height: parent.height
                        radius: 1
                        color: desk.tone
                        Behavior on width {
                            enabled: clock.date.getSeconds() !== 0
                            NumberAnimation { duration: 900 }
                        }
                    }
                }

                Text {
                    id: date
                    anchors.top: track.bottom
                    anchors.topMargin: 14
                    x: 10
                    text: clock.date.toLocaleDateString(Qt.locale(), "dddd d MMMM").toUpperCase()
                    color: Qt.alpha(desk.tone, 0.85)
                    font.family: Theme.font
                    font.pixelSize: Math.round(desk.height * 0.022)
                    font.letterSpacing: 6
                    font.weight: Font.Light
                }

                Loader {
                    id: perch
                    active: desk.modelData === Quickshell.screens[0]
                    anchors.bottom: pane.top
                    anchors.bottomMargin: -Math.round(desk.height * 0.004)
                    anchors.right: pane.right
                    anchors.rightMargin: Math.round(desk.height * 0.03)
                    sourceComponent: Owl {
                        size: Math.round(desk.height * 0.075)
                        screenX: desk.modelData.x
                        screenY: desk.modelData.y
                        watching: !desk.fullscreen && !desk.busy
                        fullscreen: desk.fullscreen
                    }
                }

                // The Pomodoro, while it runs (Productivity.qml).
                Row {
                    id: focusLine
                    readonly property bool focusing: Productivity.phase === "focus"
                    readonly property int s: Math.ceil(Productivity.left / 1000)
                    visible: Productivity.running
                    anchors.top: date.bottom
                    anchors.topMargin: 12
                    x: 10
                    spacing: 12
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(desk.height * 0.12)
                        height: 3
                        radius: 1.5
                        color: Qt.alpha(desk.tone, 0.2)
                        Rectangle {
                            width: parent.width * (1 - Productivity.left / Productivity.length)
                            height: parent.height
                            radius: 1.5
                            color: focusLine.focusing ? Theme.red : Theme.green
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: (focusLine.focusing ? "FOCUS" : "BREAK") + "  " + Math.floor(focusLine.s / 60) + ":" + String(focusLine.s % 60).padStart(2, "0")
                        color: focusLine.focusing ? Theme.red : Theme.green
                        font.family: Theme.font
                        font.pixelSize: Math.round(desk.height * 0.02)
                        font.letterSpacing: 4
                        font.features: { "tnum": 1 }
                    }
                }
            }
        }
    }
}
