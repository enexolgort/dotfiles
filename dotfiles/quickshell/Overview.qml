// Workspace overview (Super+Tab, `qs ipc call overview toggle`): every
// workspace of the focused screen as a live miniature. Click a workspace to go
// there, a window to focus it; drag a window onto another workspace (or the
// empty one at the end) to move it there. Typing filters windows by title or
// class, Enter focuses the first match, Escape closes.
// Windows are focused through the Wayland toplevel protocol and moved with the
// same dispatch as Super+Shift+N: an address-targeted hyprctl dispatch once
// crashed Hyprland 0.55.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland

Scope {
    id: overview

    property bool active: false
    property string filter: ""
    property var dragged: null       // HyprlandToplevel being dragged
    property var pendingMove: null   // { toplevel, ws }

    function open() {
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
        filter = "";
        active = true;
    }
    function close() {
        active = false;
        dragged = null;
    }
    function matches(t) {
        if (filter === "")
            return true;
        const f = filter.toLowerCase();
        return (t.title ?? "").toLowerCase().includes(f) || (t.lastIpcObject?.class ?? "").toLowerCase().includes(f);
    }
    function focusWindow(t) {
        close();
        t.wayland?.activate();
    }
    function moveTo(t, ws) {
        if (t.workspace?.id === ws)
            return;
        close();
        pendingMove = { toplevel: t, ws };
        t.wayland?.activate();
        settle.restart();
    }

    // Move once the window has focus, since the dispatch acts on the active one.
    Timer {
        id: settle
        interval: 60
        repeat: true
        property int tries: 0
        onTriggered: {
            const m = overview.pendingMove;
            if (!m) {
                stop();
                return;
            }
            if (Hyprland.activeToplevel === m.toplevel) {
                Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${m.ws} })`);
            } else if (++tries < 10) {
                return;
            }
            overview.pendingMove = null;
            tries = 0;
            stop();
        }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void {
            if (overview.active)
                overview.close();
            else
                overview.open();
        }
    }

    LazyLoader {
        active: overview.active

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
            WlrLayershell.namespace: "quickshell-overview"
            color: "transparent"

            readonly property var monitor: Hyprland.monitorFor(screen)
            readonly property real monW: monitor ? monitor.width / monitor.scale : width
            readonly property real monH: monitor ? monitor.height / monitor.scale : height
            readonly property var spaces: {
                return Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor === monitor).map(w => w.id).sort((a, b) => a - b);
            }
            readonly property int nextId: Math.max(0, ...Hyprland.workspaces.values.map(w => w.id)) + 1
            readonly property int count: spaces.length + 1
            readonly property int cols: Math.min(count, count <= 4 ? count : count <= 6 ? 3 : 4)
            readonly property real tileW: Math.min((width - 160 - (cols - 1) * 24) / cols, 520)
            readonly property real tileH: tileW * monH / monW
            readonly property real k: tileW / monW

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(Theme.crust, 0.78)
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                MouseArea {
                    anchors.fill: parent
                    onClicked: overview.close()
                }
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        if (overview.filter !== "")
                            overview.filter = "";
                        else
                            overview.close();
                    } else if (event.key === Qt.Key_Tab && (event.modifiers & Qt.MetaModifier)) {
                        overview.close();
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        const t = Hyprland.toplevels.values.find(x => x.workspace?.monitor === win.monitor && overview.matches(x));
                        if (t)
                            overview.focusWindow(t);
                    } else if (event.key === Qt.Key_Backspace) {
                        overview.filter = overview.filter.slice(0, -1);
                    } else if (event.text !== "" && event.text.charCodeAt(0) > 32 || event.text === " " && overview.filter !== "") {
                        overview.filter += event.text;
                    } else {
                        return;
                    }
                    event.accepted = true;
                }
            }

            // Filter.
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: grid.y - 72
                width: Math.max(260, hint.implicitWidth + 40)
                height: 40
                radius: 20
                color: Theme.base
                border.width: 1
                border.color: overview.filter !== "" ? Theme.mauve : Theme.surface1
                Text {
                    id: hint
                    anchors.centerIn: parent
                    text: overview.filter !== "" ? "\u{f0349}  " + overview.filter : "\u{f0349}  Type to find a window · drag to move"
                    color: overview.filter !== "" ? Theme.text : Theme.overlay0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }
            }

            Grid {
                id: grid
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 20
                columns: win.cols
                spacing: 24

                Repeater {
                    model: win.spaces.concat([win.nextId])

                    delegate: Item {
                        id: tile
                        required property int modelData
                        required property int index
                        readonly property int wsId: modelData
                        readonly property bool fresh: index === win.spaces.length
                        readonly property var ws: Hyprland.workspaces.values.find(w => w.id === wsId) ?? null
                        readonly property bool current: win.monitor?.activeWorkspace?.id === wsId
                        readonly property bool target: overview.dragged !== null && drop.containsMouse && overview.dragged.workspace?.id !== wsId
                        width: win.tileW
                        height: win.tileH + 26

                        // Entrance: rise and fade in, one after another.
                        opacity: 0
                        transform: Translate { id: rise; y: 18 }
                        Component.onCompleted: appear.start()
                        ParallelAnimation {
                            id: appear
                            PauseAnimation { duration: tile.index * 25 }
                            NumberAnimation { target: tile; property: "opacity"; to: 1; duration: 220 }
                            NumberAnimation { target: rise; property: "y"; to: 0; duration: 320; easing.type: Easing.OutCubic }
                        }

                        ClippingRectangle {
                            id: screenTile
                            width: win.tileW
                            height: win.tileH
                            radius: 10
                            color: Theme.base
                            border.width: tile.target ? 3 : tile.current ? 2 : 1
                            border.color: tile.target ? Theme.green : tile.current ? Theme.mauve : drop.containsMouse ? Theme.overlay0 : Theme.surface1
                            scale: drop.containsMouse ? 1.02 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.anim } }

                            MouseArea {
                                id: drop
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    overview.close();
                                    if (tile.ws)
                                        tile.ws.activate();
                                    else
                                        Hyprland.dispatch(`hl.dsp.focus({ workspace = ${tile.wsId} })`);
                                }
                            }

                            Text {
                                visible: tile.fresh
                                anchors.centerIn: parent
                                text: "\u{f0415}"
                                color: tile.target ? Theme.green : Theme.overlay0
                                font.family: Theme.font
                                font.pixelSize: 30
                            }

                            Repeater {
                                model: tile.ws ? tile.ws.toplevels : []
                                delegate: Item {
                                    id: thumb
                                    required property var modelData
                                    readonly property var t: modelData
                                    readonly property var ipc: t.lastIpcObject ?? {}
                                    readonly property var at: ipc.at ?? [0, 0]
                                    readonly property var size: ipc.size ?? [win.monW / 2, win.monH / 2]
                                    readonly property bool hit: overview.matches(t)
                                    readonly property string cls: ipc.class ?? ""
                                    x: (at[0] - (win.monitor?.x ?? 0)) * win.k
                                    y: (at[1] - (win.monitor?.y ?? 0)) * win.k
                                    width: Math.max(16, size[0] * win.k)
                                    height: Math.max(12, size[1] * win.k)
                                    z: ipc.floating ? 2 : 1
                                    opacity: overview.dragged === t ? 0.3 : hit ? 1 : 0.25
                                    Behavior on opacity { NumberAnimation { duration: Theme.anim } }

                                    ClippingRectangle {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        radius: 6
                                        color: Theme.surface0
                                        border.width: hand.containsMouse || (overview.filter !== "" && thumb.hit) ? 2 : 0
                                        border.color: Theme.mauve

                                        IconImage {
                                            anchors.centerIn: parent
                                            implicitSize: Math.min(parent.width, parent.height) * 0.4
                                            source: Quickshell.iconPath(DesktopEntries.heuristicLookup(thumb.cls)?.icon ?? thumb.cls.toLowerCase(), "application-x-executable")
                                            visible: !shot.hasContent
                                        }
                                        ScreencopyView {
                                            id: shot
                                            anchors.fill: parent
                                            captureSource: thumb.t.wayland
                                            live: true
                                        }
                                    }

                                    MouseArea {
                                        id: hand
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: overview.dragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                        preventStealing: true
                                        property point start
                                        onPressed: mouse => start = Qt.point(mouse.x, mouse.y)
                                        onPositionChanged: mouse => {
                                            if (!pressed)
                                                return;
                                            if (!overview.dragged && Math.hypot(mouse.x - start.x, mouse.y - start.y) > 8)
                                                overview.dragged = thumb.t;
                                            if (overview.dragged) {
                                                const p = mapToItem(ghostLayer, mouse.x, mouse.y);
                                                ghost.x = p.x - ghost.width / 2;
                                                ghost.y = p.y - ghost.height / 2;
                                            }
                                        }
                                        onReleased: mouse => {
                                            if (!overview.dragged) {
                                                overview.focusWindow(thumb.t);
                                                return;
                                            }
                                            const p = mapToItem(grid, mouse.x, mouse.y);
                                            const over = grid.childAt(p.x, p.y);
                                            const t = overview.dragged;
                                            overview.dragged = null;
                                            if (over && over.wsId !== undefined)
                                                overview.moveTo(t, over.wsId);
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.top: screenTile.bottom
                            anchors.topMargin: 6
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tile.fresh ? "New workspace" : tile.wsId + (tile.ws && tile.ws.toplevels.values.length > 0 ? "  ·  " + tile.ws.toplevels.values.length + " windows" : "")
                            color: tile.current ? Theme.mauve : Theme.subtext0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 1
                            font.bold: tile.current
                        }
                    }
                }
            }

            // What's being dragged, under the cursor.
            Item {
                id: ghostLayer
                anchors.fill: parent
                Rectangle {
                    id: ghost
                    visible: overview.dragged !== null
                    width: 190
                    height: 44
                    radius: 12
                    color: Theme.base
                    border.width: 2
                    border.color: Theme.mauve
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        IconImage {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 22
                            readonly property string cls: overview.dragged?.lastIpcObject?.class ?? ""
                            source: Quickshell.iconPath(DesktopEntries.heuristicLookup(cls)?.icon ?? cls.toLowerCase(), "application-x-executable")
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 140
                            elide: Text.ElideRight
                            text: overview.dragged?.title ?? ""
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 1
                        }
                    }
                }
            }
        }
    }
}
