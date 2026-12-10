// dmenu replacement and app launcher. scripts/qmenu.sh passes its input file
// and rofi-style options over IPC; the choice goes back through the caller's
// FIFO. `qs ipc call menu apps` lists the installed apps instead. Opening the
// menu on screen again closes it (toggle).
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: menu

    property bool active: false
    property string caller: ""
    property string prompt: ""
    property bool password: false
    property bool noCustom: false
    property bool indexOut: false
    property bool grid: false
    property bool apps: false
    property int selectedRow: 0
    property var entries: [] // { label, value, icon, index, app?, sub?, search? }
    property string query: ""
    // "f: words" in the app list searches Google instead.
    readonly property string webQuery: apps ? (query.match(/^f:\s*(.*)$/i)?.[1].trim() ?? "") : ""
    readonly property var matches: webQuery !== "" ? [
        {
            label: "Search Google: " + webQuery,
            icon: "web-browser",
            sub: "google.com, in a floating window",
            web: webQuery
        }
    ] : filter(entries, query)
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") + "/qmenu/"

    // rofi's default matching: every word must appear, in any order.
    function filter(list, q) {
        const words = q.toLowerCase().split(/\s+/).filter(w => w !== "");
        if (words.length === 0)
            return list;
        const found = list.filter(e => {
            const l = (e.search ?? e.label).toLowerCase();
            return words.every(w => l.includes(w));
        });
        // Names starting with the first word come first, then names containing it.
        const rank = e => {
            const n = e.label.toLowerCase();
            return n.startsWith(words[0]) ? 0 : n.includes(words[0]) ? 1 : 2;
        };
        return found.map((e, i) => [rank(e), i, e]).sort((a, b) => a[0] - b[0] || a[1] - b[1]).map(x => x[2]);
    }

    // timeout: a caller killed meanwhile leaves no reader on its FIFO.
    function replyTo(id, msg) {
        Quickshell.execDetached(["timeout", "2", "sh", "-c", 'printf "%s" "$1" > "$2"', "sh", msg, dir + id + ".out"]);
    }

    function close(choice) {
        if (caller !== "")
            replyTo(caller, choice === null ? "CANCEL" : "OK:" + choice);
        caller = "";
        active = false;
    }

    function accept(entry) {
        if (entry?.web) {
            close(null);
            Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/web-search.sh", entry.web]);
        } else if (entry?.app) {
            const a = entry.app;
            close(null);
            Productivity.launched(a.id);
            // execute() ignores Terminal=true.
            if (a.runInTerminal)
                Quickshell.execDetached(["kitty", "-e", ...a.command]);
            else
                a.execute();
        } else if (password)
            close(query);
        else if (entry)
            close(indexOut ? String(entry.index) : entry.value);
        else if (!noCustom && query !== "")
            close(indexOut ? "-1" : query);
    }

    function showApps() {
        const wasApps = active && apps;
        if (active)
            close(null);
        if (!wasApps)
            loadApps();
    }

    function loadApps() {
        const list = DesktopEntries.applications.values.filter(e => !e.noDisplay).sort((a, b) => a.name.localeCompare(b.name));
        entries = list.map((a, index) => ({
                    label: a.name,
                    value: a.id,
                    icon: a.icon,
                    index,
                    app: a,
                    sub: a.genericName || a.comment || "",
                    search: [a.name, a.genericName, a.comment, a.id, ...a.keywords].join(" ")
                }));
        caller = "";
        prompt = "Apps";
        password = false;
        noCustom = true;
        indexOut = false;
        grid = false;
        apps = true;
        selectedRow = 0;
        query = "";
        active = true;
    }

    function show(id, rawArgs) {
        const args = rawArgs.split("\x1f");
        let p = "", pw = false, nc = false, fmt = "s", row = 0, cols = [], sep = "\t", icons = false;
        for (let i = 0; i < args.length; i++) {
            switch (args[i]) {
            case "-p": p = args[++i] ?? ""; break;
            case "-password": pw = true; break;
            case "-no-custom": nc = true; break;
            case "-format": fmt = args[++i] ?? "s"; break;
            case "-selected-row": row = parseInt(args[++i]) || 0; break;
            case "-display-columns": cols = (args[++i] ?? "").split(",").map(n => parseInt(n) - 1); break;
            case "-display-column-separator": sep = args[++i] ?? "\t"; break;
            case "-show-icons": icons = true; break;
            case "-theme-str": case "-mesg": i++; break;
            }
        }

        if (active && p === prompt) {
            replyTo(id, "CANCEL");
            close(null);
            return;
        }
        if (active)
            close(null);

        // FileView returns the previous file's text right after a path change.
        reader.pending = { id, p, pw, nc, fmt, row, cols, sep, icons };
        reader.command = ["cat", dir + id + ".in"];
        reader.running = true;
    }

    function load(o, text) {
        const lines = text.split("\n");
        if (lines.length > 0 && lines[lines.length - 1] === "")
            lines.pop();
        const { id, p, pw, nc, fmt, row, cols, sep, icons } = o;

        entries = lines.map((line, index) => {
            const [value, meta] = line.split("\0");
            const icon = meta && meta.startsWith("icon\x1f") ? meta.slice(5) : "";
            const fields = value.split(sep);
            const label = cols.length > 0 ? cols.map(c => fields[c] ?? "").join(" ") : value;
            return { label, value, icon, index };
        });
        caller = id;
        prompt = p;
        password = pw;
        noCustom = nc;
        indexOut = fmt === "i";
        grid = icons && entries.some(e => e.icon !== "");
        apps = false;
        selectedRow = Math.min(row, Math.max(entries.length - 1, 0));
        query = "";
        active = true;
    }

    // The app list fills in only after its first use, in the background.
    Connections {
        target: DesktopEntries.applications
        Component.onCompleted: DesktopEntries.applications.values.length
        function onValuesChanged() {
            if (menu.active && menu.apps)
                menu.loadApps();
        }
    }

    Process {
        id: reader
        property var pending: null
        stdout: StdioCollector {
            onStreamFinished: menu.load(reader.pending, text)
        }
    }

    IpcHandler {
        target: "menu"
        function open(id: string, args: string): void {
            menu.show(id, args);
        }
        function close(): void {
            menu.close(null);
        }
        function apps(): void {
            menu.showApps();
        }
    }

    LazyLoader {
        active: menu.active

        PanelWindow {
            id: win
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

            // Dimmed backdrop; a click outside the card cancels.
            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.35)
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.anim
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: menu.close(null)
                }
            }

            Rectangle {
                id: card
                readonly property int cellW: menu.grid ? 236 : width - 2 * pad
                readonly property int cellH: menu.grid ? 196 : menu.apps ? 44 : 30
                readonly property int cols: menu.grid ? 4 : 1
                readonly property int rows: menu.grid ? 3 : menu.apps ? 10 : 14
                readonly property int pad: 12
                readonly property int shownRows: menu.password ? 0 : Math.min(Math.ceil(menu.matches.length / cols), rows)

                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(parent.height * 0.16)
                width: menu.grid ? cols * cellW + 2 * pad : Math.min(780, parent.width - 80)
                height: search.height + 2 * pad + (shownRows > 0 ? shownRows * cellH + pad : 0)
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
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.anim
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.anim
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on height {
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.OutCubic
                    }
                }

                MouseArea {
                    anchors.fill: parent
                }

                // Prompt, search field, match count.
                Rectangle {
                    id: search
                    x: card.pad
                    y: card.pad
                    width: card.width - 2 * card.pad
                    height: 38
                    radius: Theme.radius - 4
                    color: Theme.surface0

                    Text {
                        id: promptText
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: menu.prompt
                        visible: menu.prompt !== ""
                        color: Theme.mauve
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 2
                        font.bold: true
                    }

                    TextInput {
                        id: field
                        anchors.left: promptText.visible ? promptText.right : parent.left
                        anchors.leftMargin: 12
                        anchors.right: count.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        focus: true
                        clip: true
                        color: Theme.text
                        selectionColor: Theme.surface2
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 2
                        echoMode: menu.password ? TextInput.Password : TextInput.Normal
                        onTextChanged: {
                            menu.query = text;
                            list.currentIndex = 0;
                        }

                        Keys.onPressed: event => {
                            const k = event.key;
                            if (k === Qt.Key_Escape)
                                menu.close(null);
                            else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                                menu.accept(menu.matches[list.currentIndex]);
                            else if (k === Qt.Key_Down || (k === Qt.Key_Tab && !menu.grid))
                                list.moveCurrentIndexDown();
                            else if (k === Qt.Key_Up || k === Qt.Key_Backtab)
                                list.moveCurrentIndexUp();
                            else if (menu.grid && (k === Qt.Key_Right || k === Qt.Key_Tab))
                                list.moveCurrentIndexRight();
                            else if (menu.grid && k === Qt.Key_Left)
                                list.moveCurrentIndexLeft();
                            else if (k === Qt.Key_PageDown)
                                list.currentIndex = Math.min(list.currentIndex + card.rows * card.cols, list.count - 1);
                            else if (k === Qt.Key_PageUp)
                                list.currentIndex = Math.max(list.currentIndex - card.rows * card.cols, 0);
                            else
                                return;
                            event.accepted = true;
                        }
                    }

                    Text {
                        id: count
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !menu.password
                        text: menu.matches.length + "/" + menu.entries.length
                        color: Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }
                }

                GridView {
                    id: list
                    x: card.pad
                    y: search.y + search.height + card.pad
                    width: card.cols * card.cellW
                    height: card.shownRows * card.cellH
                    cellWidth: card.cellW
                    cellHeight: card.cellH
                    clip: true
                    visible: !menu.password
                    model: menu.matches
                    currentIndex: menu.selectedRow
                    keyNavigationWraps: true
                    highlightMoveDuration: 0
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: cell
                        required property var modelData
                        required property int index
                        readonly property bool current: GridView.isCurrentItem
                        width: card.cellW
                        height: card.cellH

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: menu.grid ? 4 : 1
                            radius: Theme.radius - 4
                            color: cell.current ? Theme.surface1 : "transparent"
                            border.color: cell.current && menu.grid ? Theme.mauve : "transparent"
                            border.width: 2

                            Image {
                                id: appIcon
                                visible: menu.apps
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28
                                height: 28
                                sourceSize.width: 56
                                sourceSize.height: 56
                                asynchronous: true
                                source: menu.apps && cell.modelData.icon ? Quickshell.iconPath(cell.modelData.icon, "application-x-executable") : ""
                            }

                            Image {
                                id: icon
                                visible: menu.grid
                                anchors.top: parent.top
                                anchors.topMargin: 8
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - 16
                                height: parent.height - 44
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 320
                                source: !menu.grid || cell.modelData.icon === "" ? "" : cell.modelData.icon.startsWith("/") ? "file://" + cell.modelData.icon : Quickshell.iconPath(cell.modelData.icon, true)
                            }

                            Text {
                                id: label
                                anchors.left: menu.apps ? appIcon.right : parent.left
                                anchors.right: menu.apps ? undefined : parent.right
                                anchors.leftMargin: menu.apps ? 12 : 10
                                anchors.rightMargin: 10
                                anchors.bottom: menu.grid ? parent.bottom : undefined
                                anchors.bottomMargin: 8
                                anchors.verticalCenter: menu.grid ? undefined : parent.verticalCenter
                                horizontalAlignment: menu.grid ? Text.AlignHCenter : Text.AlignLeft
                                text: cell.modelData.label
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: cell.current ? Theme.text : Theme.subtext0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + 1
                                font.bold: menu.apps
                            }

                            Text {
                                visible: menu.apps
                                anchors.left: label.right
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: cell.modelData.sub ?? ""
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.overlay0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            // Not onEntered: a menu opening under a still pointer would lose its selected row.
                            onPositionChanged: list.currentIndex = cell.index
                            onClicked: menu.accept(cell.modelData)
                        }
                    }
                }
            }
        }
    }
}
