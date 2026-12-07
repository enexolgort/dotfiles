// Clock; click opens a month calendar (scroll or arrows change month).
import QtQuick
import Quickshell

BarButton {
    id: clockButton
    text: clock.date.toLocaleString(Qt.locale(), "ddd dd MMM  HH:mm")
    color: Theme.mauve
    bold: true
    tooltip: cal.open ? "" : clock.date.toLocaleDateString(Qt.locale(), Locale.LongFormat)
    onLeftClicked: cal.open = !cal.open

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    PopupPanel {
        id: cal
        target: clockButton

        Column {
            id: calColumn
            spacing: 8
            property date shown: new Date()
            readonly property int year: shown.getFullYear()
            readonly property int month: shown.getMonth()
            // Monday first: offset of the 1st in the grid.
            readonly property int offset: (new Date(year, month, 1).getDay() + 6) % 7
            readonly property int days: new Date(year, month + 1, 0).getDate()

            function step(n) {
                shown = new Date(year, month + n, 1);
            }

            Connections {
                target: cal
                function onOpenChanged() {
                    if (cal.open) calColumn.shown = new Date();
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                BarButton { text: "\uf053"; onLeftClicked: calColumn.step(-1) }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 150
                    horizontalAlignment: Text.AlignHCenter
                    text: calColumn.shown.toLocaleDateString(Qt.locale(), "MMMM yyyy")
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 2
                    font.bold: true
                }
                BarButton { text: "\uf054"; onLeftClicked: calColumn.step(1) }
            }

            Grid {
                columns: 7
                spacing: 2
                Repeater {
                    model: 7
                    delegate: Text {
                        required property int index
                        width: 32
                        horizontalAlignment: Text.AlignHCenter
                        text: Qt.locale().dayName((index + 1) % 7, Locale.ShortFormat).slice(0, 2)
                        color: index >= 5 ? Theme.peach : Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                        font.bold: true
                    }
                }
                Repeater {
                    model: 42
                    delegate: Rectangle {
                        required property int index
                        readonly property int day: index - calColumn.offset + 1
                        readonly property bool inMonth: day >= 1 && day <= calColumn.days
                        readonly property bool today: inMonth && day === clock.date.getDate()
                            && calColumn.month === clock.date.getMonth() && calColumn.year === clock.date.getFullYear()
                        width: 32
                        height: 26
                        radius: 8
                        color: today ? Theme.mauve : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: parent.inMonth ? parent.day : ""
                            color: parent.today ? Theme.crust : (index % 7 >= 5 ? Theme.peach : Theme.text)
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            font.bold: parent.today
                        }
                    }
                }
            }

            WheelHandler {
                onWheel: event => calColumn.step(event.angleDelta.y > 0 ? -1 : 1)
            }
        }
    }
}
