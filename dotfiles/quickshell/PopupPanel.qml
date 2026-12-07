// A popup card under a bar item; closes on a click anywhere else.
import QtQuick
import Quickshell
import Quickshell.Hyprland

PopupWindow {
    id: panel
    required property Item target
    property bool open: false
    default property alias content: body.data
    property int padding: 14

    anchor.item: target
    anchor.rect.width: target.width
    anchor.rect.height: target.height + 8
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    implicitWidth: body.implicitWidth + padding * 2
    implicitHeight: body.implicitHeight + padding * 2
    color: "transparent"
    visible: open || card.opacity > 0

    HyprlandFocusGrab {
        windows: [panel]
        active: panel.open
        onCleared: panel.open = false
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.base
        border.width: 1
        border.color: Theme.mauve
        opacity: panel.open ? 1 : 0
        transform: Translate { y: panel.open ? 0 : -8; Behavior on y { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } } }
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }

        Item {
            id: body
            anchors.fill: parent
            anchors.margins: panel.padding
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
        }
    }
}
