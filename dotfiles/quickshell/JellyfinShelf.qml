// Jellyfin shelf: posters for Continue watching and Recently added
// (scripts/jellyfin-shelf.sh). A poster opens its page in Jellyfin, one click
// from Play. Needs ~/.config/quickshell/jellyfin.json; says so until then.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

BarButton {
    id: shelf

    property var d: ({})
    text: "\u{f0fce}"
    color: Theme.peach
    tooltip: card.open ? "" : "Jellyfin: continue watching, recently added"
    onLeftClicked: {
        card.open = !card.open;
        if (card.open)
            load.running = true;
    }
    onRightClicked: Quickshell.execDetached(["xdg-open", d.web ?? "http://mnemosyne:8096/web/"])

    Process {
        id: load
        command: [Run.scripts + "jellyfin-shelf.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    shelf.d = JSON.parse(text);
                } catch (e) {
                    shelf.d = { error: "unreachable" };
                }
            }
        }
    }

    component Shelf: Column {
        id: row
        required property string title
        required property var items
        spacing: 8
        visible: items.length > 0
        width: 640

        Text {
            text: row.title
            color: Theme.subtext0
            font.family: Theme.font
            font.pixelSize: Theme.fontSize - 1
            font.bold: true
            font.letterSpacing: 2
        }
        ListView {
            width: parent.width
            height: 214
            orientation: ListView.Horizontal
            spacing: 10
            clip: true
            model: row.items
            boundsBehavior: Flickable.StopAtBounds
            delegate: MouseArea {
                id: poster
                required property var modelData
                width: 120
                height: 214
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    card.open = false;
                    Quickshell.execDetached(["xdg-open", poster.modelData.link]);
                }

                ClippingRectangle {
                    id: art
                    width: 120
                    height: 180
                    radius: 8
                    color: Theme.surface0
                    border.width: poster.containsMouse ? 2 : 0
                    border.color: Theme.peach
                    scale: poster.containsMouse ? 1.04 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.anim } }
                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 16
                        visible: cover.status !== Image.Ready
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: "\u{f0fce}\n\n" + poster.modelData.title
                        color: Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                    Image {
                        id: cover
                        anchors.fill: parent
                        source: poster.modelData.image
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.height: 360
                    }
                    // Watched so far.
                    Rectangle {
                        visible: poster.modelData.progress > 0
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 4
                        color: Qt.rgba(0, 0, 0, 0.5)
                        Rectangle {
                            width: parent.width * poster.modelData.progress
                            height: parent.height
                            color: Theme.peach
                        }
                    }
                }
                Column {
                    anchors.top: art.bottom
                    anchors.topMargin: 4
                    width: parent.width
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: poster.modelData.title
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                        font.bold: true
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: poster.modelData.sub
                        color: Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 3
                    }
                }
            }
        }
    }

    PopupPanel {
        id: card
        target: shelf

        Column {
            width: 640
            spacing: 14

            Text {
                text: "\u{f0fce}  Jellyfin"
                color: Theme.peach
                font.family: Theme.font
                font.pixelSize: Theme.fontSize + 3
                font.bold: true
            }

            Text {
                visible: shelf.d.error !== undefined || (!shelf.d.error && shelf.d.resume === undefined)
                width: parent.width
                wrapMode: Text.Wrap
                textFormat: Text.StyledText
                color: Theme.subtext0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                text: shelf.d.error === "setup"
                    ? "Create an API key in Jellyfin (Dashboard › API Keys), then write it to <b>~/.config/quickshell/jellyfin.json</b>:<br><br><tt>{\"url\": \"http://mnemosyne:8096\", \"apiKey\": \"…\", \"user\": \"your Jellyfin user name\"}</tt>"
                    : shelf.d.error === "user" ? "No Jellyfin user by the name in jellyfin.json."
                    : shelf.d.error === "unreachable" ? "Jellyfin didn't answer (wrong key, or the server is down)."
                    : "Loading…"
            }

            Shelf {
                title: "CONTINUE WATCHING"
                items: shelf.d.resume ?? []
            }
            Shelf {
                title: "RECENTLY ADDED"
                items: shelf.d.latest ?? []
            }
        }
    }
}
