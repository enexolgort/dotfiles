// Universal search (Super+R, `qs ipc call search toggle`): one box for apps
// (most launched first), maths, unit and currency conversion (qalc, with
// dotfiles/qalculate/qalc.cfg), tailnet hosts to SSH into, files under ~ (fd),
// the Jellyfin library (scripts/jellyfin-search.sh), and asking athena.
// A query starting with ":" searches emoji instead (data/emoji.tsv, from
// Unicode's emoji-test.txt); Enter copies one.
// Arrows move, Enter acts, Escape closes. Slow sources fill in as they answer.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

Scope {
    id: search

    property bool active: false
    property string query: ""
    property var files: []
    property var media: []
    property string calc: ""        // qalc's answer for `query`
    property var emoji: []          // [char, name, group]
    property int current: 0
    readonly property string q: query.trim()

    // Plain arithmetic, without qalc: digits, operators, brackets.
    function arithmetic(s) {
        if (!/^[\d\s+\-*/().,^%]+$/.test(s) || !/\d\s*[+\-*/^%]\s*[\d(]/.test(s))
            return "";
        try {
            const v = Function("return (" + s.replace(/,/g, ".").replace(/\^/g, "**") + ")")();
            return typeof v === "number" && isFinite(v) ? String(Math.round(v * 1e10) / 1e10) : "";
        } catch (e) {
            return "";
        }
    }
    function score(e, words) {
        const n = e.name.toLowerCase();
        const base = n.startsWith(words[0]) ? 0 : n.includes(words[0]) ? 1 : 2;
        const used = Productivity.usage[e.id]?.n ?? 0;
        return base - Math.min(0.9, used / 20);
    }

    // One flat list, in sections: { section, glyph?, icon?, image?, title, sub, act }
    readonly property var results: {
        const out = [];
        const s = q;
        if (s === "")
            return out;
        if (s.startsWith(":")) {
            const ew = s.slice(1).toLowerCase().split(/\s+/).filter(w => w !== "");
            emoji.filter(e => ew.every(w => e[1].includes(w) || e[2].toLowerCase().includes(w)))
                .sort((a, b) => (ew.length && !a[1].startsWith(ew[0])) - (ew.length && !b[1].startsWith(ew[0])))
                .slice(0, 40)
                .forEach(e => out.push({ section: "Emoji", glyph: e[0], emoji: true, title: e[1], sub: e[2], act: () => Quickshell.execDetached(["wl-copy", e[0]]) }));
            return out;
        }
        const words = s.toLowerCase().split(/\s+/);

        const math = calc !== "" ? calc : arithmetic(s);
        if (math !== "")
            out.push({ section: "Calculator", glyph: "\u{f00ec}", title: "= " + math, sub: "Enter copies it", act: () => Quickshell.execDetached(["wl-copy", math.replace(/^.*= */, "")]) });

        DesktopEntries.applications.values
            .filter(e => !e.noDisplay && words.every(w => [e.name, e.genericName, e.comment, e.id, ...e.keywords].join(" ").toLowerCase().includes(w)))
            .map(e => [score(e, words), e])
            .sort((a, b) => a[0] - b[0])
            .slice(0, 6)
            .forEach(([, e]) => out.push({ section: "Apps", icon: e.icon, title: e.name, sub: e.genericName || e.comment || "", act: () => {
                    Productivity.launched(e.id);
                    if (e.runInTerminal)
                        Quickshell.execDetached(["kitty", "-e", ...e.command]);
                    else
                        e.execute();
                } }));

        Fleet.hosts.filter(h => !h.self && h.name.toLowerCase().includes(words[0]))
            .forEach(h => out.push({ section: "Hosts", glyph: "\u{f0318}", title: "SSH into " + h.name, sub: h.online ? h.ip : "offline", act: () => Quickshell.execDetached(["kitty", "--title", "ssh " + h.name, "ssh", h.name]) }));

        for (const m of media)
            out.push({ section: "Jellyfin", glyph: "\u{f0fce}", image: m.image, title: m.title, sub: m.sub, act: () => Quickshell.execDetached(["xdg-open", m.link]) });

        for (const f of files)
            out.push({ section: "Files", glyph: f.endsWith("/") ? "\u{f024b}" : "\u{f0214}", title: f.replace(/\/$/, "").split("/").pop(), sub: "~/" + f, act: () => Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") + "/" + f]) });

        out.push({ section: "Ask", glyph: "\u{f06a9}", title: "Ask athena: " + s, sub: "local model", act: () => Quickshell.execDetached(["qs", "ipc", "call", "ask", "question", s]) });
        return out;
    }

    function open() {
        query = "";
        files = [];
        media = [];
        calc = "";
        current = 0;
        active = true;
    }
    function run(i) {
        const r = results[i];
        if (!r)
            return;
        active = false;
        r.act();
    }

    onQChanged: {
        current = 0;
        files = [];
        media = [];
        calc = "";
        slow.restart();
    }

    // Slow sources wait for typing to pause; a stale answer is dropped.
    Timer {
        id: slow
        interval: 220
        onTriggered: {
            const s = search.q;
            if (s.startsWith(":"))
                return;
            if (s.length >= 2) {
                fd.asked = s;
                fd.command = ["fd", "--max-results", "6", "--ignore-case", "--fixed-strings", "--exclude", ".cache", "--exclude", "node_modules", s, Quickshell.env("HOME")];
                fd.running = true;
            }
            if (s.length >= 3) {
                jf.asked = s;
                jf.command = [Run.scripts + "jellyfin-search.sh", s];
                jf.running = true;
            }
            // qalc for conversions ("5 km to mi", "20 EUR in USD"): on other
            // words it makes up units.
            if (/\d/.test(s) && /\s(to|in)\s+\S/i.test(s)) {
                qalc.asked = s;
                qalc.command = ["sh", "-c", "command -v qalc >/dev/null && exec qalc -t -- \"$1\"", "sh", s];
                qalc.running = true;
            }
        }
    }
    Process {
        id: fd
        property string asked
        stdout: StdioCollector {
            onStreamFinished: {
                if (fd.asked !== search.q)
                    return;
                const home = Quickshell.env("HOME") + "/";
                search.files = text.split("\n").filter(l => l !== "").map(l => l.startsWith(home) ? l.slice(home.length) : l);
            }
        }
    }
    Process {
        id: jf
        property string asked
        stdout: StdioCollector {
            onStreamFinished: {
                if (jf.asked !== search.q)
                    return;
                try {
                    search.media = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Process {
        id: qalc
        property string asked
        stdout: StdioCollector {
            onStreamFinished: {
                const a = text.trim();
                // qalc echoes words it can't use; only keep a real answer.
                if (qalc.asked === search.q && a !== "" && a !== search.q && !/^error|warning/i.test(a) && /\d/.test(a))
                    search.calc = a;
            }
        }
    }

    FileView {
        path: Quickshell.shellDir + "/data/emoji.tsv"
        onLoaded: search.emoji = text().split("\n").filter(l => l !== "").map(l => l.split("\t"))
    }

    IpcHandler {
        target: "search"
        function toggle(): void {
            if (search.active)
                search.active = false;
            else
                search.open();
        }
        // Opens it with text already typed, e.g. from a script.
        function query(text: string): void {
            search.open();
            search.query = text;
        }
    }

    LazyLoader {
        active: search.active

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
            WlrLayershell.namespace: "quickshell-menu"
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.35)
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                MouseArea {
                    anchors.fill: parent
                    onClicked: search.active = false
                }
            }

            Rectangle {
                id: card
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(parent.height * 0.16)
                width: Math.min(760, parent.width - 80)
                height: field.height + 24 + (list.count > 0 ? Math.min(list.contentHeight, 470) + 12 : 0)
                radius: Theme.radius
                color: Theme.base
                border.color: Theme.surface1
                border.width: 1
                clip: true
                opacity: 0
                scale: 0.96
                Component.onCompleted: {
                    opacity = 1;
                    scale = 1;
                }
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                MouseArea {
                    anchors.fill: parent
                }

                Rectangle {
                    id: field
                    x: 12
                    y: 12
                    width: card.width - 24
                    height: 44
                    radius: Theme.radius - 4
                    color: Theme.surface0
                    Text {
                        id: glass
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{f0349}"
                        color: Theme.mauve
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 6
                    }
                    TextInput {
                        id: input
                        anchors.left: glass.right
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        focus: true
                        clip: true
                        color: Theme.text
                        selectionColor: Theme.surface2
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 4
                        text: search.query
                        onTextChanged: search.query = text
                        Text {
                            visible: input.text === ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Apps, files, hosts, films, 12*7, 5 km to mi, :emoji…"
                            color: Theme.overlay0
                            font: input.font
                        }
                        Keys.onPressed: event => {
                            const k = event.key;
                            if (k === Qt.Key_Escape)
                                search.active = false;
                            else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                                search.run(search.current);
                            else if (k === Qt.Key_Down || k === Qt.Key_Tab)
                                search.current = Math.min(search.current + 1, search.results.length - 1);
                            else if (k === Qt.Key_Up || k === Qt.Key_Backtab)
                                search.current = Math.max(search.current - 1, 0);
                            else
                                return;
                            event.accepted = true;
                        }
                    }
                }

                ListView {
                    id: list
                    x: 12
                    y: field.y + field.height + 8
                    width: card.width - 24
                    height: Math.min(contentHeight, 470)
                    clip: true
                    model: search.results
                    currentIndex: search.current
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: 0
                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                    delegate: Column {
                        id: item
                        required property var modelData
                        required property int index
                        readonly property bool first: index === 0 || search.results[index - 1]?.section !== modelData.section
                        width: ListView.view.width

                        Text {
                            visible: item.first
                            topPadding: item.index === 0 ? 2 : 8
                            bottomPadding: 3
                            leftPadding: 10
                            text: item.modelData.section.toUpperCase()
                            color: Theme.overlay0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 3
                            font.bold: true
                            font.letterSpacing: 2
                        }
                        MouseArea {
                            width: parent.width
                            height: 44
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: search.current = item.index
                            onClicked: search.run(item.index)

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 1
                                radius: Theme.radius - 4
                                color: search.current === item.index ? Theme.surface1 : "transparent"
                            }
                            Item {
                                id: lead
                                x: 10
                                width: 30
                                height: parent.height
                                IconImage {
                                    anchors.centerIn: parent
                                    visible: (item.modelData.icon ?? "") !== ""
                                    implicitSize: 28
                                    source: visible ? Quickshell.iconPath(item.modelData.icon, "application-x-executable") : ""
                                }
                                ClippingRectangle {
                                    anchors.centerIn: parent
                                    visible: (item.modelData.image ?? "") !== ""
                                    width: 26
                                    height: 36
                                    radius: 4
                                    color: Theme.surface0
                                    Image {
                                        anchors.fill: parent
                                        source: parent.visible ? item.modelData.image : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: !item.modelData.icon && !item.modelData.image
                                    text: item.modelData.glyph ?? ""
                                    color: item.modelData.section === "Ask" ? Theme.mauve : item.modelData.section === "Calculator" ? Theme.green : Theme.subtext0
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize + (item.modelData.emoji ? 12 : 6)
                                }
                            }
                            Text {
                                id: title
                                anchors.left: lead.right
                                anchors.leftMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, parent.width * 0.55)
                                elide: Text.ElideRight
                                text: item.modelData.title
                                textFormat: Text.PlainText
                                color: search.current === item.index ? Theme.text : Theme.subtext0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + (item.modelData.section === "Calculator" ? 4 : 1)
                                font.bold: true
                            }
                            Text {
                                anchors.left: title.right
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideMiddle
                                text: item.modelData.sub ?? ""
                                textFormat: Text.PlainText
                                color: Theme.overlay0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 1
                            }
                        }
                    }
                }
            }
        }
    }
}
