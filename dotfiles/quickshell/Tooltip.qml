// Hover tooltip under a bar item. Text may use simple HTML (<b>, <i>, <br>).
import QtQuick
import Quickshell

PopupWindow {
    id: tip
    required property Item target
    property string text: ""
    property bool show: false

    anchor.item: target
    anchor.rect.width: target.width
    anchor.rect.height: target.height + 6
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    implicitWidth: label.implicitWidth + 24
    implicitHeight: label.implicitHeight + 16
    color: "transparent"
    visible: delay.ready && show && text !== ""

    Timer {
        id: delay
        property bool ready: false
        interval: 450
        running: tip.show
        onTriggered: ready = true
    }
    onShowChanged: if (!show) delay.ready = false

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: Theme.mantle
        border.width: 1
        border.color: Theme.mauve

        Text {
            id: label
            anchors.centerIn: parent
            // The feed scripts write Pango <span color=…>; Qt rich text wants <font>.
            text: tip.text.replace(/<span (?:color|foreground)="([^"]+)">/g, '<font color="$1">').replace(/<\/span>/g, "</font>").replace(/\n/g, "<br>")
            textFormat: Text.StyledText
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize + 1
        }
    }
}
