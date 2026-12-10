// Ask athena (Super+I, hypr/scripts/ask-athena.sh): a prompt over the screen
// whose answer streams from Ollama on athena, without a browser. Super+Shift+I
// opens it with the selected text as context. Esc only hides it: the answer
// keeps coming, and Super+I brings back the conversation, to read it or follow
// up, until Ctrl+N, a selection or a question from a script. athena's model has one slot,
// shared with Open WebUI and vault-gardener: an answer may wait for its turn.
// The OBS privacy cover hides it (namespace quickshell-ask).
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: ask

    // One of athena's aiModels (nixOS/hosts/athena/vars.nix).
    property string model: "qwen3.5:9b"
    property string url: "http://athena:11434/api/chat"

    property bool active: false
    property string context: ""
    property var messages: []   // { role, content }
    property string answer: ""
    property bool waiting: false
    onWaitingChanged: Athena.asking = waiting
    property string error: ""
    property string lastQuestion: ""
    property string stats: ""   // "412 tokens · 38 tok/s · 10.8s" once an answer is done

    // Sent ahead of every conversation, never shown.
    property string persona: "You are athena, the owl that lives on a homelab server named after the goddess. " + "You are sharp, warm and a little dry: you answer first, plainly, then add only what helps. " + "No filler, no \"great question\", no apologies for being an AI. A light touch of wit is welcome, never at the cost of a clear answer. " + "Use Markdown when it helps (code blocks, short lists). If you don't know, say so in one line."

    // idle · thinking (no token yet) · talking · done · error
    readonly property string mood: error !== "" ? "error" : waiting && answer === "" ? "thinking" : waiting ? "talking" : answer !== "" ? "done" : "idle"

    property string quip: ""
    function pickQuip() {
        const h = new Date().getHours();
        const hello = h < 5 ? "Up late. What's keeping you?" : h < 12 ? "Morning. What are we figuring out?" : h < 18 ? "Afternoon. Ask away." : "Evening. What's on your mind?";
        const quips = [hello, hello, "Hoo's asking?", "Ask anything. I'll pretend it's easy.", "The owl is listening…", "Wisdom on tap, within reason."];
        quip = quips[Math.floor(Math.random() * quips.length)];
    }
    readonly property var musings: ["Thinking…", "Consulting the scrolls…", "Ruffling feathers…", "Asking the goddess…", "Waiting for athena's slot…", "Hmm…"]
    property int musing: 0

    function reset() {
        req.running = false;
        waiting = false;
        messages = [];
        answer = "";
        error = "";
        context = "";
        lastQuestion = "";
        stats = "";
        pickQuip();
    }
    function open(withSelection) {
        if (withSelection) {
            reset();
            selection.running = true;
        }
        if (messages.length === 0)
            pickQuip();
        active = true;
    }

    function send(question) {
        if (question.trim() === "" || waiting)
            return;
        if (answer !== "")
            messages = messages.concat([{ role: "assistant", content: answer }]);
        const content = messages.length === 0 && context !== "" ? "Context:\n```\n" + context + "\n```\n\n" + question : question;
        messages = messages.concat([{ role: "user", content }]);
        lastQuestion = question.trim();
        answer = "";
        error = "";
        stats = "";
        musing = Math.floor(Math.random() * musings.length);
        waiting = true;
        req.command = ["curl", "-sSN", "--max-time", "1800", ask.url, "-d", JSON.stringify({
                model: ask.model,
                messages: [{ role: "system", content: ask.persona }].concat(ask.messages),
                stream: true,
                think: false
            })];
        req.running = true;
    }

    function close() {
        active = false;
    }

    // Fed to the owl (Owl.qml, scripts/owl-feed.py): summed up here.
    Connections {
        target: Athena
        function onFed(name, kind, text) {
            ask.reset();
            ask.context = text;
            ask.open(false);
            ask.send("This is " + kind + ", \"" + name + "\". Sum it up in a few lines: what it is and what matters in it.");
        }
    }

    IpcHandler {
        target: "ask"
        function toggle(): void {
            if (ask.active)
                ask.close();
            else
                ask.open(false);
        }
        function selection(): void {
            ask.open(true);
        }
        // Opens it already asking, e.g. from a script.
        function question(text: string): void {
            ask.reset();
            ask.open(false);
            ask.send(text);
        }
    }

    Process {
        id: selection
        command: ["sh", "-c", "wl-paste --primary --no-newline 2>/dev/null | head -c 8000"]
        stdout: StdioCollector {
            onStreamFinished: ask.context = text.trim()
        }
    }

    Process {
        id: req
        stdout: SplitParser {
            onRead: line => {
                try {
                    const j = JSON.parse(line);
                    if (j.error)
                        ask.error = j.error;
                    else
                        ask.answer += j.message?.content ?? "";
                    if (j.done && j.eval_count && j.eval_duration)
                        ask.stats = j.eval_count + " tokens · " + Math.round(j.eval_count / (j.eval_duration / 1e9)) + " tok/s · " + (j.total_duration / 1e9).toFixed(1) + "s";
                } catch (e) {}
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "" && ask.answer === "") ask.error = "athena didn't answer (" + text.trim().replace(/^curl: \(\d+\) /, "") + ")"
        }
        onExited: {
            ask.waiting = false;
            // Answered while hidden: a chime says it's ready.
            if (!ask.active && ask.answer !== "")
                Sound.play("completion-success");
        }
    }

    Timer {
        running: ask.mood === "thinking"
        interval: 1800
        repeat: true
        onTriggered: ask.musing = (ask.musing + 1) % ask.musings.length
    }

    LazyLoader {
        active: ask.active

        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "quickshell-ask"
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.3)
                MouseArea {
                    anchors.fill: parent
                    onClicked: ask.close()
                }
            }

            Rectangle {
                id: card
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(parent.height * 0.14)
                width: Math.min(820, parent.width - 80)
                height: Math.min(parent.height * 0.72, head.height + body.height + 28)
                radius: Theme.radius
                color: Theme.base
                border.width: 1
                border.color: ask.mood === "error" ? Theme.red : ask.waiting ? Theme.mauve : Theme.surface1
                clip: true
                Behavior on border.color { ColorAnimation { duration: Theme.anim } }

                opacity: 0
                transform: Translate { id: slide; y: -12 }
                Component.onCompleted: entrance.start()
                ParallelAnimation {
                    id: entrance
                    NumberAnimation { target: card; property: "opacity"; to: 1; duration: Theme.anim; easing.type: Easing.OutCubic }
                    NumberAnimation { target: slide; property: "y"; to: 0; duration: Theme.anim + 60; easing.type: Easing.OutBack }
                }
                Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                // Thinking: a sweep along the top edge.
                Rectangle {
                    visible: ask.waiting
                    y: 0
                    height: 2
                    width: card.width / 4
                    color: Theme.mauve
                    radius: 1
                    SequentialAnimation on x {
                        running: ask.waiting
                        loops: Animation.Infinite
                        NumberAnimation { from: -card.width / 4; to: card.width; duration: 1200; easing.type: Easing.InOutQuad }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                }

                Column {
                    id: head
                    x: 14
                    y: 14
                    width: card.width - 28
                    spacing: 8

                    Rectangle {
                        width: parent.width
                        height: 42
                        radius: Theme.radius - 4
                        color: Theme.surface0

                        Row {
                            id: prompt
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            // The owl: tilts its head while thinking, bobs
                            // while talking, shakes on errors, blinks when idle.
                            Text {
                                id: owl
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\u{f03d2}"
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + 8
                                color: ({ thinking: Theme.peach, talking: Theme.mauve, done: Theme.green, error: Theme.red })[ask.mood] ?? Theme.mauve
                                Behavior on color { ColorAnimation { duration: Theme.anim } }
                                transform: Translate { id: owlShift }

                                SequentialAnimation on rotation {
                                    running: ask.mood === "thinking"
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running) owl.rotation = 0
                                    NumberAnimation { to: -14; duration: 500; easing.type: Easing.InOutSine }
                                    PauseAnimation { duration: 300 }
                                    NumberAnimation { to: 10; duration: 600; easing.type: Easing.InOutSine }
                                    PauseAnimation { duration: 400 }
                                }
                                SequentialAnimation {
                                    running: ask.mood === "talking"
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running) owlShift.y = 0
                                    NumberAnimation { target: owlShift; property: "y"; to: -2; duration: 220; easing.type: Easing.OutQuad }
                                    NumberAnimation { target: owlShift; property: "y"; to: 0; duration: 220; easing.type: Easing.InQuad }
                                }
                                Connections {
                                    target: ask
                                    function onMoodChanged() {
                                        if (ask.mood === "error")
                                            shake.restart();
                                    }
                                }
                                SequentialAnimation {
                                    id: shake
                                    NumberAnimation { target: owlShift; property: "x"; to: -4; duration: 50 }
                                    NumberAnimation { target: owlShift; property: "x"; to: 4; duration: 80 }
                                    NumberAnimation { target: owlShift; property: "x"; to: -3; duration: 80 }
                                    NumberAnimation { target: owlShift; property: "x"; to: 0; duration: 60 }
                                }
                                SequentialAnimation {
                                    running: ask.mood === "idle" || ask.mood === "done"
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running) owl.opacity = 1
                                    PauseAnimation { duration: 3200 }
                                    NumberAnimation { target: owl; property: "opacity"; to: 0.25; duration: 70 }
                                    NumberAnimation { target: owl; property: "opacity"; to: 1; duration: 110 }
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "athena"
                                color: Theme.mauve
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + 2
                                font.bold: true
                            }
                        }
                        TextInput {
                            id: field
                            anchors.left: prompt.right
                            anchors.leftMargin: 12
                            anchors.right: modelName.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            focus: true
                            clip: true
                            color: Theme.text
                            selectionColor: Theme.surface2
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 2
                            Text {
                                visible: field.text === ""
                                text: ask.messages.length ? "Follow-up…" : ask.context !== "" ? "What about this?" : ask.quip
                                color: Theme.overlay0
                                font: field.font
                            }
                            Keys.onPressed: event => {
                                const ctrl = event.modifiers & Qt.ControlModifier;
                                if (event.key === Qt.Key_Escape)
                                    ask.close();
                                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    ask.send(field.text);
                                    field.text = "";
                                } else if (ctrl && event.key === Qt.Key_C && field.selectedText === "" && ask.answer !== "")
                                    Quickshell.execDetached(["wl-copy", ask.answer]);
                                else if (ctrl && event.key === Qt.Key_N)
                                    ask.reset();
                                else
                                    return;
                                event.accepted = true;
                            }
                        }
                        Text {
                            id: modelName
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: ask.mood === "thinking" ? ask.musings[ask.musing] : ask.model
                            color: ask.mood === "thinking" ? Theme.peach : Theme.overlay0
                            font.italic: ask.mood === "thinking"
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 1
                        }
                    }

                    // The question being answered.
                    Text {
                        visible: ask.lastQuestion !== ""
                        width: parent.width
                        leftPadding: 4
                        text: "\u{f0369}  " + ask.lastQuestion
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        color: Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        font.italic: true
                    }

                    // The selection sent as context.
                    Rectangle {
                        visible: ask.context !== ""
                        width: parent.width
                        height: Math.min(ctx.implicitHeight, 60) + 12
                        radius: 6
                        color: Theme.mantle
                        border.width: 1
                        border.color: Theme.surface0
                        clip: true
                        Rectangle { width: 3; height: parent.height; color: Theme.peach; radius: 1 }
                        Text {
                            id: ctx
                            x: 12
                            y: 6
                            width: parent.width - 20
                            text: ask.context
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            color: Theme.subtext0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 1
                        }
                    }
                }

                Flickable {
                    id: body
                    x: 18
                    anchors.top: head.bottom
                    anchors.topMargin: 10
                    width: card.width - 36
                    height: answerText.text === "" ? 0 : Math.min(contentHeight, card.parent.height * 0.72 - head.height - 40)
                    contentHeight: answerText.implicitHeight + 34
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    // Follow the stream while it's at the bottom.
                    onContentHeightChanged: if (ask.waiting) contentY = Math.max(0, contentHeight - height)

                    Text {
                        id: answerText
                        width: parent.width
                        text: ask.error !== "" ? "Hoo. " + ask.error : ask.answer !== "" ? ask.answer : ask.waiting ? "…" : ""
                        textFormat: ask.error !== "" ? Text.PlainText : Text.MarkdownText
                        wrapMode: Text.Wrap
                        color: ask.error !== "" ? Theme.red : Theme.text
                        linkColor: Theme.blue
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 1
                        lineHeight: 1.2
                        onLinkActivated: link => Qt.openUrlExternally(link)
                    }

                    Row {
                        anchors.top: answerText.bottom
                        anchors.topMargin: 12
                        visible: !ask.waiting && ask.answer !== ""
                        spacing: 16
                        Text {
                            visible: ask.stats !== ""
                            text: "\u{f03d2} " + ask.stats
                            color: Theme.green
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 2
                        }
                        Text {
                            text: "Enter: follow-up    Ctrl+C: copy answer    Ctrl+N: new    Esc: hide"
                            color: Theme.overlay0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 2
                        }
                    }
                }
            }
        }
    }
}
