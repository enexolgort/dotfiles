// A clickable text module with hover zoom, colour animation and a tooltip.
import QtQuick

MouseArea {
    id: root
    property string text: ""
    property color color: Theme.text
    property color background: "transparent"
    property string tooltip: ""
    property bool bold: false
    property int padding: 8
    property real fontScale: 1

    signal leftClicked
    signal rightClicked
    signal middleClicked
    signal scrolled(int delta)

    implicitWidth: label.implicitWidth + padding * 2
    implicitHeight: Theme.barHeight - 8
    // Centred in a Row; a Column overrides y, so no anchors here.
    y: parent ? (parent.height - height) / 2 : 0
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor

    onClicked: mouse => {
        if (mouse.button === Qt.RightButton) rightClicked();
        else if (mouse.button === Qt.MiddleButton) middleClicked();
        else leftClicked();
    }
    onWheel: wheel => scrolled(wheel.angleDelta.y > 0 ? 1 : -1)

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: root.background !== Qt.color("transparent") ? root.background : Theme.surface0
        opacity: root.background !== Qt.color("transparent") ? 1 : (root.containsMouse ? 1 : 0)
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        Behavior on color { ColorAnimation { duration: Theme.anim } }
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.color
        font.family: Theme.font
        font.pixelSize: Math.round(Theme.fontSize * root.fontScale)
        font.bold: root.bold
        scale: root.containsMouse ? 1.12 : 1
        Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutBack } }
        Behavior on color { ColorAnimation { duration: Theme.anim } }
    }

    Tooltip {
        target: root
        text: root.tooltip
        show: root.containsMouse
    }
}
