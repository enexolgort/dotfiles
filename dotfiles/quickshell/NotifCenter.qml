// Notification popups (top right, under the bar) and the history drawer from
// the right edge (the bar's bell, `qs ipc call notifs toggle`). State lives in
// Notifs.qml. Twitch alerts get their own animated card.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Services.Notifications

Scope {
    id: center

    // One notification: icon or image, summary, body, actions, close.
    component Card: Rectangle {
        id: card
        required property Notification n
        property bool compact: false
        readonly property bool twitch: n.appName === "Twitch"
        readonly property string icon: Notifs.iconFor(n)

        implicitHeight: body.implicitHeight + 24
        radius: Theme.radius
        color: Theme.base
        border.width: twitch ? 0 : 1
        border.color: n.urgency === NotificationUrgency.Critical ? Theme.red : n.urgency === NotificationUrgency.Low ? Theme.surface1 : Theme.mauve
        clip: true

        // Twitch: purple, with a light sweeping across.
        Rectangle {
            anchors.fill: parent
            visible: card.twitch
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#9146ff" }
                GradientStop { position: 1; color: "#5c16c5" }
            }
            Rectangle {
                width: 80
                height: parent.height * 2
                y: -parent.height / 2
                rotation: 20
                opacity: 0.25
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: "white" }
                    GradientStop { position: 1; color: "transparent" }
                }
                NumberAnimation on x {
                    loops: Animation.Infinite
                    from: -120
                    to: card.width + 120
                    duration: 2200
                }
            }
        }

        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Notifs.activate(card.n)
        }

        Row {
            id: body
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 12

            Item {
                width: card.compact ? 28 : 40
                height: width
                ClippingRectangle {
                    anchors.fill: parent
                    radius: 8
                    color: "transparent"
                    visible: card.icon !== "" && !card.twitch
                    Image {
                        anchors.fill: parent
                        source: card.icon
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 80
                        asynchronous: true
                    }
                }
                Text {
                    anchors.centerIn: parent
                    visible: card.icon === "" || card.twitch
                    text: card.twitch ? "\u{f0543}" : "\u{f009a}"
                    color: card.twitch ? "white" : Theme.mauve
                    font.family: Theme.font
                    font.pixelSize: card.compact ? 18 : 26
                }
            }

            Column {
                width: parent.width - (card.compact ? 28 : 40) - 12 - 20
                spacing: 3
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: card.n.summary
                    textFormat: Text.PlainText
                    color: card.twitch ? "white" : Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + (card.twitch ? 2 : 0)
                    font.bold: true
                }
                Text {
                    width: parent.width
                    visible: text !== ""
                    text: card.n.body
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: card.compact ? 2 : 4
                    elide: Text.ElideRight
                    color: card.twitch ? Qt.rgba(1, 1, 1, 0.9) : Theme.subtext0
                    linkColor: Theme.blue
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                    onLinkActivated: link => Qt.openUrlExternally(link)
                }
                Text {
                    text: card.n.appName + "  ·  " + Notifs.ago(card.n)
                    color: card.twitch ? Qt.rgba(1, 1, 1, 0.7) : Theme.overlay0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 3
                }
                Flow {
                    width: parent.width
                    spacing: 6
                    visible: card.n.actions.filter(a => a.identifier !== "default").length > 0
                    topPadding: 4
                    Repeater {
                        model: card.n.actions.filter(a => a.identifier !== "default")
                        delegate: BarButton {
                            required property NotificationAction modelData
                            text: modelData?.text ?? ""
                            implicitHeight: 24
                            color: Theme.text
                            background: Theme.surface0
                            fontScale: 0.9
                            onLeftClicked: modelData?.invoke()
                        }
                    }
                }
            }

            Text {
                text: "\u{f0156}"
                color: card.twitch ? "white" : Theme.overlay0
                opacity: hover.containsMouse || close.containsMouse ? 1 : 0.4
                font.family: Theme.font
                font.pixelSize: 14
                MouseArea {
                    id: close
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.n.dismiss()
                }
            }
        }
    }

    // Popups.
    PanelWindow {
        visible: Notifs.popups.length > 0
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        anchors {
            top: true
            right: true
        }
        margins.top: 6
        margins.right: 10
        implicitWidth: 390
        implicitHeight: Math.max(1, stack.implicitHeight)
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-notifs"
        color: "transparent"

        Column {
            id: stack
            width: parent.width
            spacing: 8
            move: Transition {
                NumberAnimation { properties: "y"; duration: Theme.anim; easing.type: Easing.OutCubic }
            }

            Repeater {
                model: Notifs.popups
                delegate: Card {
                    id: pop
                    required property var modelData
                    n: modelData
                    width: stack.width
                    // Slide in from the right.
                    x: shown ? 0 : width + 20
                    property bool shown: false
                    Component.onCompleted: shown = true
                    Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                    readonly property int timeout: n.urgency === NotificationUrgency.Critical ? 0 : n.expireTimeout > 0 ? n.expireTimeout : (twitch ? 8000 : 6000)

                    Connections {
                        target: pop.n
                        function onClosed() {
                            Notifs.drop(pop.n);
                        }
                    }
                    Timer {
                        interval: pop.timeout
                        running: pop.timeout > 0 && !hoverPause.hovered
                        onTriggered: {
                            Notifs.drop(pop.n);
                            if (pop.n.transient)
                                pop.n.expire();
                        }
                    }
                    HoverHandler {
                        id: hoverPause
                    }
                    // Time left.
                    Rectangle {
                        visible: pop.timeout > 0
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.leftMargin: parent.radius
                        height: 2
                        color: pop.twitch ? "white" : Theme.mauve
                        opacity: 0.5
                        width: parent.width - 2 * parent.radius
                        NumberAnimation on width {
                            running: pop.timeout > 0 && !hoverPause.hovered
                            from: pop.width - 2 * pop.radius
                            to: 0
                            duration: pop.timeout
                        }
                    }
                }
            }
        }
    }

    // History drawer.
    LazyLoader {
        active: Notifs.drawer || slide.x < 1

        PanelWindow {
            id: drawerWin
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors {
                top: true
                bottom: true
                right: true
            }
            margins.top: 6
            margins.bottom: 10
            margins.right: 10
            implicitWidth: 410
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: Notifs.drawer ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            WlrLayershell.namespace: "quickshell-notifs"
            exclusionMode: ExclusionMode.Normal
            color: "transparent"

            HyprlandFocusGrab {
                windows: [drawerWin]
                active: Notifs.drawer
                onCleared: Notifs.drawer = false
            }

            Rectangle {
                id: panel
                width: parent.width
                height: parent.height
                x: slide.x * (width + 20)
                radius: Theme.radius
                color: Qt.alpha(Theme.base, 0.97)
                border.width: 1
                border.color: Theme.surface1
                focus: true
                Keys.onEscapePressed: Notifs.drawer = false

                // Newest first, grouped by app.
                readonly property var groups: {
                    const byApp = {};
                    const order = [];
                    for (const n of Notifs.history.slice().reverse()) {
                        if (!byApp[n.appName]) {
                            byApp[n.appName] = [];
                            order.push(n.appName);
                        }
                        byApp[n.appName].push(n);
                    }
                    return order.map(app => ({ app, items: byApp[app] }));
                }

                Column {
                    id: head
                    x: 14
                    y: 14
                    width: parent.width - 28
                    spacing: 10

                    Row {
                        width: parent.width
                        spacing: 6
                        Text {
                            width: parent.width - dndButton.width - clearButton.width - 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Notifications"
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 4
                            font.bold: true
                        }
                        BarButton {
                            id: dndButton
                            text: Notifs.dnd ? "\u{f009b}  Do not disturb" : "\u{f009a}  Do not disturb"
                            color: Notifs.dnd ? Theme.crust : Theme.subtext0
                            background: Notifs.dnd ? Theme.mauve : Theme.surface0
                            onLeftClicked: Notifs.dnd = !Notifs.dnd
                        }
                        BarButton {
                            id: clearButton
                            text: "\u{f0b5f}"
                            color: Theme.subtext0
                            background: Theme.surface0
                            tooltip: "Clear all"
                            onLeftClicked: Notifs.clear()
                        }
                    }
                    Rectangle {
                        visible: Notifs.stream
                        width: parent.width
                        height: 30
                        radius: 8
                        color: Qt.alpha(Theme.red, 0.15)
                        Text {
                            anchors.centerIn: parent
                            text: "\u{f0567}  Live: only Twitch and OBS pop up"
                            color: Theme.red
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 1
                        }
                    }
                }

                Text {
                    visible: Notifs.count === 0
                    anchors.centerIn: parent
                    text: "\u{f0f3c}\n\nAll caught up"
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.overlay0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 1
                }

                ListView {
                    anchors.top: head.bottom
                    anchors.topMargin: 12
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    x: 14
                    width: parent.width - 28
                    clip: true
                    spacing: 14
                    model: panel.groups
                    delegate: Column {
                        id: group
                        required property var modelData
                        width: ListView.view.width
                        spacing: 6
                        Row {
                            width: parent.width
                            Text {
                                width: parent.width - groupClear.width
                                anchors.verticalCenter: parent.verticalCenter
                                text: group.modelData.app + "  " + group.modelData.items.length
                                color: Theme.subtext0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 1
                                font.bold: true
                            }
                            BarButton {
                                id: groupClear
                                text: "\u{f0156}"
                                color: Theme.overlay0
                                implicitHeight: 20
                                tooltip: "Clear " + group.modelData.app
                                onLeftClicked: Notifs.clear(group.modelData.app)
                            }
                        }
                        Repeater {
                            model: group.modelData.items
                            delegate: Card {
                                required property var modelData
                                n: modelData
                                compact: true
                                width: group.width
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        id: slide
        x: Notifs.drawer ? 0 : 1
        Behavior on x {
            NumberAnimation {
                duration: Theme.anim + 80
                easing.type: Easing.OutCubic
            }
        }
    }

    // Opening the drawer clears the popups: they're all in it.
    Connections {
        target: Notifs
        function onDrawerChanged() {
            if (Notifs.drawer)
                Notifs.popups = [];
        }
    }
}
