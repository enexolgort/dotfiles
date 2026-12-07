// Productivity dashboard (Super+K, `qs ipc call focus toggle`): the day's
// numbers, a Pomodoro timer with the week's focus time, tasks with optional
// reminders, and the apps you launch most. In the bar it shows the countdown
// while a timer runs, else the pending tasks. State: Productivity.qml.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets

BarButton {
    id: dash

    property string screenName: ""
    readonly property var p: Productivity
    readonly property color accent: p.phase === "focus" ? Theme.red : Theme.green

    text: p.running ? "\u{f0517} " + p.clock(p.left) : p.pending.length > 0 ? "\u{f0134} " + p.pending.length : "\u{f0134}"
    color: p.running ? accent : p.pending.some(t => t.at && t.at <= p.now) ? Theme.yellow : Theme.subtext0
    tooltip: card.open ? "" : (p.running ? (p.phase === "focus" ? "Focus" : "Break") + ", " + p.clock(p.left) + " left\n" : "")
        + p.pending.length + " tasks to do · " + p.doneToday.length + " done today · " + p.duration(p.focusToday) + " focus"
        + "\nClick: dashboard · Right-click: start/pause the timer"
    onLeftClicked: Productivity.open = !card.open
    onRightClicked: p.toggleTimer()

    Connections {
        target: Productivity
        function onOpenChanged() {
            card.open = Productivity.open && (dash.screenName === "" || dash.screenName === Hyprland.focusedMonitor?.name);
        }
    }

    // A circle button with a glyph.
    component Round: MouseArea {
        id: rb
        property string glyph
        property color tint: Theme.text
        property int size: 34
        width: size
        height: size
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: rb.containsMouse ? Theme.surface1 : Theme.surface0
        }
        Text {
            anchors.centerIn: parent
            text: rb.glyph
            color: rb.tint
            font.family: Theme.font
            font.pixelSize: rb.size * 0.45
        }
    }
    component Heading: Text {
        color: Theme.subtext0
        font.family: Theme.font
        font.pixelSize: Theme.fontSize - 2
        font.bold: true
        font.letterSpacing: 2
    }

    PopupPanel {
        id: card
        target: dash
        onOpenChanged: {
            if (!open)
                Productivity.open = false;
            else
                input.forceActiveFocus();
        }

        Column {
            width: 440
            spacing: 16

            // Today.
            Row {
                spacing: 10
                Repeater {
                    model: [
                        { glyph: "\u{f012c}", value: dash.p.doneToday.length, label: "done today", color: Theme.green },
                        { glyph: "\u{f0134}", value: dash.p.pending.length, label: "to do", color: Theme.blue },
                        { glyph: "\u{f0517}", value: dash.p.duration(dash.p.focusToday), label: "focus today", color: Theme.red }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: (440 - 20) / 3
                        height: 62
                        radius: 12
                        color: Theme.surface0
                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.glyph + "  " + modelData.value
                                color: modelData.color
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + 4
                                font.bold: true
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                color: Theme.subtext0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 2
                            }
                        }
                    }
                }
            }

            // Focus timer.
            Row {
                spacing: 18

                Item {
                    width: 132
                    height: 132
                    Canvas {
                        id: ring
                        anchors.fill: parent
                        readonly property real f: 1 - dash.p.left / dash.p.length
                        onFChanged: requestPaint()
                        Connections {
                            target: Theme
                            function onTextChanged() {
                                ring.requestPaint();
                            }
                        }
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            const c = width / 2;
                            ctx.lineWidth = 8;
                            ctx.lineCap = "round";
                            ctx.strokeStyle = String(Theme.surface0);
                            ctx.beginPath();
                            ctx.arc(c, c, c - 6, 0, 2 * Math.PI);
                            ctx.stroke();
                            ctx.strokeStyle = String(dash.accent);
                            ctx.beginPath();
                            ctx.arc(c, c, c - 6, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.max(0.001, f));
                            ctx.stroke();
                        }
                    }
                    Column {
                        anchors.centerIn: parent
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: dash.p.clock(dash.p.left)
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: 28
                            font.weight: Font.Light
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: dash.p.phase === "focus" ? "focus" : dash.p.phase === "short" ? "short break" : "long break"
                            color: dash.accent
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 2
                        }
                        // Sessions done in this round of four.
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            topPadding: 6
                            spacing: 5
                            Repeater {
                                model: 4
                                delegate: Rectangle {
                                    required property int index
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: index < dash.p.cycle ? Theme.red : Theme.surface1
                                }
                            }
                        }
                    }
                }

                Column {
                    width: 440 - 132 - 18
                    spacing: 12
                    anchors.verticalCenter: parent.verticalCenter

                    Row {
                        spacing: 8
                        Round {
                            size: 44
                            glyph: dash.p.running ? "\u{f03e4}" : "\u{f040a}"
                            tint: dash.accent
                            onClicked: dash.p.toggleTimer()
                        }
                        Round {
                            anchors.verticalCenter: parent.verticalCenter
                            glyph: "\u{f04ad}"
                            onClicked: dash.p.skip()
                        }
                        Round {
                            anchors.verticalCenter: parent.verticalCenter
                            glyph: "\u{f0450}"
                            onClicked: dash.p.reset()
                        }
                    }

                    // Focus time per day this week, Monday first.
                    Row {
                        id: week
                        spacing: 6
                        readonly property var days: {
                            const d = new Date(dash.p.now);
                            const monday = new Date(d.getFullYear(), d.getMonth(), d.getDate() - (d.getDay() + 6) % 7, 12);
                            return Array.from({ length: 7 }, (_, i) => {
                                const t = new Date(monday.getFullYear(), monday.getMonth(), monday.getDate() + i, 12).getTime();
                                return {
                                    label: new Date(t).toLocaleDateString(Qt.locale(), "ddd").slice(0, 2),
                                    sec: dash.p.focusDays[dash.p.dayKey(t)] ?? 0,
                                    today: dash.p.sameDay(t, dash.p.now),
                                    future: t > dash.p.now && !dash.p.sameDay(t, dash.p.now)
                                };
                            });
                        }
                        readonly property real peak: Math.max(3600, ...days.map(d => d.sec))
                        Repeater {
                            model: week.days
                            delegate: Column {
                                required property var modelData
                                spacing: 3
                                Item {
                                    width: 26
                                    height: 40
                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        width: parent.width
                                        height: modelData.future ? 3 : Math.max(3, parent.height * modelData.sec / week.peak)
                                        radius: 4
                                        color: modelData.future ? Theme.surface0 : modelData.today ? Theme.red : Qt.alpha(Theme.red, 0.45)
                                    }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.label
                                    color: modelData.today ? Theme.red : Theme.overlay0
                                    font.bold: modelData.today
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize - 4
                                }
                            }
                        }
                    }
                }
            }

            // Tasks.
            Column {
                width: 440
                spacing: 6

                Heading {
                    text: "TASKS"
                }
                Rectangle {
                    width: parent.width
                    height: 36
                    radius: 10
                    color: Theme.surface0
                    border.width: input.activeFocus ? 1 : 0
                    border.color: Theme.mauve
                    TextInput {
                        id: input
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text
                        selectionColor: Theme.mauve
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        clip: true
                        onAccepted: {
                            dash.p.add(text);
                            text = "";
                        }
                        Keys.onEscapePressed: card.open = false
                        Text {
                            visible: input.text === ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Add a task…  (end with @18:00 for a reminder)"
                            color: Theme.overlay0
                            font: input.font
                        }
                    }
                }

                ListView {
                    width: parent.width
                    height: Math.min(contentHeight, 220)
                    clip: true
                    spacing: 2
                    boundsBehavior: Flickable.StopAtBounds
                    // To do (reminders first, by time), then what's done today.
                    model: dash.p.pending.slice().sort((a, b) => (a.at || Infinity) - (b.at || Infinity) || a.created - b.created).concat(dash.p.doneToday)
                    delegate: MouseArea {
                        id: row
                        required property var modelData
                        readonly property var t: modelData
                        readonly property bool due: !t.done && t.at && t.at <= dash.p.now
                        width: ListView.view.width
                        height: 32
                        hoverEnabled: true
                        onClicked: dash.p.toggle(t.id)

                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            color: row.containsMouse ? Theme.surface0 : "transparent"
                        }
                        Text {
                            id: box
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.t.done ? "\u{f0135}" : "\u{f0131}"
                            color: row.t.done ? Theme.green : Theme.overlay0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 3
                        }
                        Text {
                            anchors.left: box.right
                            anchors.leftMargin: 10
                            anchors.right: when.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: row.t.text
                            font.strikeout: row.t.done
                            color: row.t.done ? Theme.overlay0 : Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                        }
                        Text {
                            id: when
                            anchors.right: del.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !row.t.done && row.t.at > 0
                            text: "\u{f0020} " + new Date(row.t.at).toLocaleTimeString(Qt.locale(), "HH:mm")
                                + (dash.p.sameDay(row.t.at, dash.p.now) ? "" : " tmrw")
                            color: row.due ? Theme.yellow : Theme.subtext0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 2
                        }
                        Text {
                            id: del
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u{f0156}"
                            color: Theme.overlay0
                            opacity: row.containsMouse ? 1 : 0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dash.p.remove(row.t.id)
                            }
                        }
                    }
                }
                Text {
                    visible: dash.p.pending.length === 0 && dash.p.doneToday.length === 0
                    text: "Nothing to do. Type above to add a task."
                    color: Theme.overlay0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                }
            }

            // Quick access: most launched apps, recent launches weighing more.
            Column {
                width: 440
                spacing: 8
                Heading {
                    text: "QUICK ACCESS"
                }
                Text {
                    visible: dash.p.topApps.length === 0
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: "Apps you launch from Super+D gather here, most used first."
                    color: Theme.overlay0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                }
                Grid {
                    columns: 4
                    spacing: 8
                    Repeater {
                        model: dash.p.topApps
                        delegate: MouseArea {
                            id: app
                            required property var modelData
                            width: (440 - 24) / 4
                            height: 64
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                card.open = false;
                                dash.p.launched(modelData.id);
                                if (modelData.runInTerminal)
                                    Quickshell.execDetached(["kitty", "-e", ...modelData.command]);
                                else
                                    modelData.execute();
                            }
                            Rectangle {
                                anchors.fill: parent
                                radius: 12
                                color: app.containsMouse ? Theme.surface1 : Theme.surface0
                            }
                            Column {
                                anchors.centerIn: parent
                                spacing: 4
                                IconImage {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    implicitSize: 28
                                    source: Quickshell.iconPath(app.modelData.icon, "application-x-executable")
                                }
                                Text {
                                    width: app.width - 12
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: app.modelData.name
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize - 3
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
