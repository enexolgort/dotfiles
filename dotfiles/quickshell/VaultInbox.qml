// Vault inbox: what vault-gardener on athena waits for you to approve (a
// weekly run's groups, request previews), answered from the bar. Shows only
// while something waits; the full page stays one click away.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

BarButton {
    id: inbox

    readonly property string url: "http://athena:3010"
    property var summary: ({})
    property var status: null
    property string message: ""
    readonly property int count: (summary.waiting ?? 0) + (summary.requests ?? 0)
    readonly property var groups: (status?.run?.groups ?? []).filter(g => !g.answer)
    readonly property var requests: (status?.requests ?? []).filter(r => r.status === "preview" || r.status === "question")

    visible: count > 0 || card.open
    text: "\u{f0e66} " + count
    color: Theme.green
    tooltip: card.open ? "" : count + " waiting in the vault gardener\nClick: review · Right-click: open the page"
    onLeftClicked: {
        card.open = !card.open;
        if (card.open)
            refresh();
    }
    onRightClicked: Run.sh(`xdg-open ${url}`)

    function refresh() {
        statusProc.running = true;
    }
    // The page only takes actions carrying its own header.
    function post(path, body) {
        message = "…";
        act.command = ["curl", "-fsS", "-m", "30", "-X", "POST", "-H", "X-Gardener: 1", "-H", "Content-Type: application/json", "-d", JSON.stringify(body), url + path];
        act.running = true;
    }

    Process {
        id: summaryProc
        command: ["curl", "-fsS", "-m", "5", inbox.url + "/api/summary"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    inbox.summary = JSON.parse(text);
                } catch (e) {
                    inbox.summary = {};
                }
            }
        }
    }
    Timer {
        interval: 120000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: summaryProc.running = true
    }

    Process {
        id: statusProc
        command: ["curl", "-fsS", "-m", "8", inbox.url + "/api/status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    inbox.status = JSON.parse(text);
                } catch (e) {
                    inbox.status = null;
                }
            }
        }
    }

    Process {
        id: act
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    inbox.message = JSON.parse(text).message ?? "";
                } catch (e) {
                    inbox.message = "";
                }
                statusProc.running = true;
                summaryProc.running = true;
            }
        }
        onExited: code => {
            if (code !== 0)
                inbox.message = "The gardener didn't take it (curl exit " + code + ")";
        }
    }

    PopupPanel {
        id: card
        target: inbox

        Column {
            width: 420
            spacing: 10

            Text {
                text: "\u{f0e66}  Vault gardener"
                color: Theme.green
                font.family: Theme.font
                font.pixelSize: Theme.fontSize + 3
                font.bold: true
            }

            Text {
                visible: inbox.groups.length === 0 && inbox.requests.length === 0
                width: parent.width
                text: inbox.status === null ? "Loading…" : "Nothing waiting. Next run " + new Date(inbox.summary.nextRun ?? 0).toLocaleString(Qt.locale(), "ddd d MMM HH:mm") + "."
                color: Theme.subtext0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
            }

            // Groups from the weekly run.
            Repeater {
                model: inbox.groups
                delegate: Item {
                    id: group
                    required property var modelData
                    width: 420
                    height: Math.max(54, gtext.implicitHeight + 16)
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius - 4
                        color: Theme.mantle
                    }
                    Text {
                        id: gtext
                        x: 10
                        y: 8
                        width: parent.width - 100
                        text: "<b>" + (group.modelData.icon ?? "") + " " + group.modelData.title + "</b><br>" + (group.modelData.text ?? "").split("\n").slice(1).join(" ").replace(/</g, "&lt;")
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        BarButton {
                            text: "\u{f012c}"
                            color: Theme.green
                            tooltip: "Accept"
                            onLeftClicked: inbox.post("/api/run/answer", { key: group.modelData.key, action: "a" })
                        }
                        BarButton {
                            text: "\u{f0156}"
                            color: Theme.red
                            tooltip: "Reject"
                            onLeftClicked: inbox.post("/api/run/answer", { key: group.modelData.key, action: "r" })
                        }
                    }
                }
            }

            Row {
                visible: inbox.groups.length > 1
                spacing: 6
                BarButton {
                    text: "Accept all"
                    color: Theme.crust
                    background: Theme.green
                    onLeftClicked: inbox.post("/api/run/answer", { key: "*", action: "a" })
                }
                BarButton {
                    text: "Reject all"
                    color: Theme.text
                    background: Theme.surface0
                    onLeftClicked: inbox.post("/api/run/answer", { key: "*", action: "r" })
                }
            }

            // Requests: a preview to accept, or a question to answer on the page.
            Repeater {
                model: inbox.requests
                delegate: Item {
                    id: request
                    required property var modelData
                    readonly property bool question: modelData.status === "question"
                    width: 420
                    height: Math.max(54, rtext.implicitHeight + 16)
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius - 4
                        color: Theme.mantle
                        border.width: 1
                        border.color: request.question ? Theme.yellow : "transparent"
                    }
                    Text {
                        id: rtext
                        x: 10
                        y: 8
                        width: parent.width - 100
                        text: "<b>" + (request.question ? "\u{f02d7} Question" : "\u{f0cb6} Request") + "</b>  " + (request.modelData.text ?? "").replace(/</g, "&lt;")
                            + "<br><i>" + (request.question ? request.modelData.question : request.modelData.summary ?? "").replace(/</g, "&lt;") + "</i>"
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        maximumLineCount: 5
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        BarButton {
                            visible: !request.question
                            text: "\u{f012c}"
                            color: Theme.green
                            tooltip: "Accept"
                            onLeftClicked: inbox.post("/api/requests/" + request.modelData.id + "/answer", { action: "a" })
                        }
                        BarButton {
                            visible: !request.question
                            text: "\u{f0156}"
                            color: Theme.red
                            tooltip: "Reject"
                            onLeftClicked: inbox.post("/api/requests/" + request.modelData.id + "/answer", { action: "r" })
                        }
                        BarButton {
                            visible: request.question
                            text: "Reply \u{f0142}"
                            color: Theme.yellow
                            onLeftClicked: Run.sh(`xdg-open ${inbox.url}`)
                        }
                    }
                }
            }

            Row {
                width: parent.width
                spacing: 8
                Text {
                    width: parent.width - pageButton.width - 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: inbox.message
                    elide: Text.ElideRight
                    color: Theme.subtext0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                }
                BarButton {
                    id: pageButton
                    text: "Open the page \u{f0142}"
                    color: Theme.subtext0
                    onLeftClicked: {
                        card.open = false;
                        Run.sh(`xdg-open ${inbox.url}`);
                    }
                }
            }
        }
    }
}
