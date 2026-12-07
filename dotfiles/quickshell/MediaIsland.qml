// Now playing (any MPRIS player: Spotify, Jellyfin in the browser, mpv…):
// a pill in the bar's centre with spinning cover art, the track and a small
// visualiser; click opens the full card. Its colour comes from the cover.
// cava (cava.conf) runs only while something plays.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Mpris

MouseArea {
    id: island

    readonly property var players: Mpris.players.values
    readonly property MprisPlayer player: players.find(p => p.isPlaying) ?? players.find(p => (p.trackTitle ?? "") !== "") ?? null
    readonly property bool playing: player?.isPlaying ?? false
    property var bars: []
    readonly property string art: player?.trackArtUrl ?? ""

    // The cover's most vivid colour, kept readable on the bar.
    readonly property color tint: {
        let best = null, score = -1;
        for (const c of quant.colors) {
            const s = c.hsvSaturation * c.hsvValue;
            if (s > score) {
                score = s;
                best = c;
            }
        }
        if (!best || score < 0.08)
            return Theme.pink;
        const light = Theme.base.hslLightness > 0.5;
        return Qt.hsla(best.hslHue, Math.max(0.45, best.hslSaturation), light ? 0.38 : 0.72, 1);
    }

    visible: player !== null
    implicitWidth: row.implicitWidth + 16
    implicitHeight: Theme.barHeight - 8
    y: parent ? (parent.height - height) / 2 : 0
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => {
        if (mouse.button === Qt.RightButton)
            player?.togglePlaying();
        else if (mouse.button === Qt.MiddleButton)
            player?.next();
        else
            card.open = !card.open;
    }
    onWheel: wheel => wheel.angleDelta.y > 0 ? player?.previous() : player?.next()

    ColorQuantizer {
        id: quant
        source: island.art
        depth: 3
        rescaleSize: 64
    }

    Process {
        id: cava
        running: island.playing
        command: ["cava", "-p", Run.home + "/.config/quickshell/cava.conf"]
        stdout: SplitParser {
            onRead: line => island.bars = line.split(";").filter(x => x !== "").map(x => Number(x) / 100)
        }
        onRunningChanged: if (!running) island.bars = []
    }

    // MPRIS doesn't signal position changes; poll while the card is open.
    Timer {
        interval: 1000
        running: card.open && island.playing
        repeat: true
        onTriggered: island.player?.positionChanged()
    }

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: Qt.alpha(island.tint, island.containsMouse ? 0.22 : 0.12)
        Behavior on color { ColorAnimation { duration: 600 } }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8

        // A spinning record.
        ClippingRectangle {
            width: 18
            height: 18
            radius: 9
            anchors.verticalCenter: parent.verticalCenter
            color: island.tint
            Image {
                anchors.fill: parent
                source: island.art
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 64
                asynchronous: true
            }
            RotationAnimation on rotation {
                running: island.playing
                loops: Animation.Infinite
                from: 0
                to: 360
                duration: 6000
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 220)
            elide: Text.ElideRight
            text: (island.player?.trackTitle ?? "") + (island.player?.trackArtist ? "  ·  " + island.player.trackArtist : "")
            color: island.playing ? island.tint : Theme.overlay0
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            font.bold: true
            Behavior on color { ColorAnimation { duration: 600 } }
        }

        // Four bars from the visualiser's low, low-mid, mid and high bands.
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            visible: island.playing
            height: 14
            Repeater {
                model: [3, 7, 12, 18]
                delegate: Rectangle {
                    required property int modelData
                    anchors.bottom: parent.bottom
                    width: 3
                    radius: 1.5
                    height: 2 + 12 * Math.min(1, island.bars[modelData] ?? 0)
                    color: island.tint
                    Behavior on height { NumberAnimation { duration: 60 } }
                }
            }
        }
    }

    Tooltip {
        target: island
        show: island.containsMouse && !card.open
        text: (island.player?.identity ?? "") + "\nClick: player · Right-click: play/pause · Middle-click or scroll: next/previous"
    }

    PopupPanel {
        id: card
        target: island

        Column {
            width: 300
            spacing: 12

            ClippingRectangle {
                width: 300
                height: 300
                radius: Theme.radius - 2
                color: Qt.alpha(island.tint, 0.3)
                Image {
                    anchors.fill: parent
                    source: island.art
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 600
                    asynchronous: true
                }
                // The visualiser rises from the bottom of the cover.
                Row {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 3
                    Repeater {
                        model: 24
                        delegate: Rectangle {
                            required property int index
                            anchors.bottom: parent.bottom
                            width: (300 - 23 * 3) / 24
                            height: 2 + 90 * Math.min(1, island.bars[index] ?? 0)
                            radius: 2
                            color: island.tint
                            opacity: 0.85
                            Behavior on height { NumberAnimation { duration: 60 } }
                        }
                    }
                }
            }

            Column {
                width: parent.width
                spacing: 2
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: island.player?.trackTitle ?? ""
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 4
                    font.bold: true
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: [island.player?.trackArtist, island.player?.trackAlbum].filter(x => x).join("  ·  ")
                    color: island.tint
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }
            }

            // Progress; click to seek.
            Column {
                width: parent.width
                spacing: 4
                visible: (island.player?.length ?? 0) > 0
                MouseArea {
                    width: parent.width
                    height: 10
                    cursorShape: island.player?.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: mouse => {
                        if (island.player?.canSeek)
                            island.player.position = island.player.length * mouse.x / width;
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 4
                        radius: 2
                        color: Theme.surface0
                        Rectangle {
                            width: parent.width * Math.min(1, (island.player?.position ?? 0) / Math.max(1, island.player?.length ?? 1))
                            height: parent.height
                            radius: 2
                            color: island.tint
                        }
                    }
                }
                Item {
                    width: parent.width
                    height: 14
                    function fmt(s) {
                        s = Math.floor(s);
                        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
                    }
                    Text {
                        text: parent.fmt(island.player?.position ?? 0)
                        color: Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                    Text {
                        anchors.right: parent.right
                        text: parent.fmt(island.player?.length ?? 0)
                        color: Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 18
                BarButton {
                    text: "\u{f04ae}"
                    fontScale: 1.6
                    color: Theme.text
                    implicitHeight: 40
                    onLeftClicked: island.player?.previous()
                }
                BarButton {
                    text: island.playing ? "\u{f03e4}" : "\u{f040a}"
                    fontScale: 2
                    color: Theme.crust
                    background: island.tint
                    implicitHeight: 44
                    padding: 12
                    onLeftClicked: island.player?.togglePlaying()
                }
                BarButton {
                    text: "\u{f04ad}"
                    fontScale: 1.6
                    color: Theme.text
                    implicitHeight: 40
                    onLeftClicked: island.player?.next()
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: island.players.length > 1
                text: island.player?.identity ?? ""
                color: Theme.overlay0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 2
            }
        }
    }
}
