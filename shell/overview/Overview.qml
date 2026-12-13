import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.retro

// The overview (Super + Tab): workspaces 1 to 9 as little screens with
// their windows in place. Click a window to go to it, click a workspace to go
// there, drag a window onto another workspace to send it there. Arrows and
// Enter, or a number key, work too.
// Send mode (Super + Shift + Tab): the same board picks where the focused
// window goes, empty workspaces too, or a new empty one; keys only.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown
    WlrLayershell.namespace: Theme.riceId + "-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    property bool shown: false
    property int sel: 1                       // the workspace the keys point at; 0 = a new empty one (send mode)
    property bool sending: false              // send mode: Enter sends the window instead of going there
    property string sendAddr: ""              // the window being sent
    readonly property var sendWin: Clients.list.find(c => c.address === sendAddr) ?? null
    readonly property bool follow: Settings.all?.workspaces?.follow ?? true
    readonly property var mon: Clients.monitors.find(m => m.name === screen?.name) ?? { x: 0, y: 0, width: 1920, height: 1080, activeWorkspace: 1 }

    function open() { sending = false; sendAddr = ""; show() }
    // Send mode: remember the focused window first (the board takes the keys once it opens)
    function send() {
        sending = true
        // only a window on the workspace you look at (an empty one has nothing to send)
        const t = Hyprland.activeToplevel
        const here = t && (!t.workspace || !Hyprland.focusedWorkspace || t.workspace.id === Hyprland.focusedWorkspace.id)
        const a = here ? String(t.address ?? "") : ""
        sendAddr = !a ? "" : a.startsWith("0x") ? a : "0x" + a
        show()
    }
    function show() {
        const name = Hyprland.focusedMonitor?.name
        screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0]
        Clients.refresh()
        const now = Hyprland.focusedWorkspace?.id ?? Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1
        sel = now >= 1 && now <= 9 ? now : 1
        shown = true
        grid.forceActiveFocus()
    }
    function close() { shown = false }
    function go(ws) { close(); Clients.goTo(ws) }
    // Enter, a number or a click: go there, or in send mode send the window there
    function use(ws) {
        if (!sending) { if (ws > 0) go(ws); return }
        if (!sendAddr) return
        const addr = sendAddr
        close()
        Clients.moveTo(addr, ws > 0 ? ws : "emptynm", follow)
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { win.shown ? win.close() : win.open() }
        function send(): void   { win.shown && win.sending ? win.close() : win.send() }
        function open(): void   { win.open() }
        function close(): void  { win.close() }
    }
    // Windows that open, close or move while it is open
    Connections {
        target: Hyprland
        enabled: win.shown
        function onRawEvent(event) {
            if (["openwindow", "closewindow", "movewindowv2", "changefloatingmode"].includes(event.name)) Clients.refresh()
        }
    }

    Rectangle { anchors.fill: parent; color: Theme.alpha(Theme.ink, 0.55) }
    MouseArea { anchors.fill: parent; onClicked: win.close() }

    readonly property real cellW: Math.min((width - 160) / 3, (height - (sending ? 260 : 200)) / 3 * mon.width / mon.height)
    readonly property real cellH: cellW * mon.height / mon.width
    readonly property real k: cellW / mon.width          // screen pixels to overview pixels

    Column {
        anchors.centerIn: parent
        spacing: 14

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: !win.sending ? "Overview   ·   click a window to go to it, drag it to move it, Esc to close"
                : !win.sendWin ? "Send a window   ·   no window to send: focus one first   ·   Esc to close"
                : "Send  \u201c" + (win.sendWin.title || win.sendWin.class).slice(0, 48) + "\u201d  to   ·   arrows + Enter, 1\u20139, 0 = 10, N = new empty one   ·   Esc"
            font.family: Theme.uiFont; font.pixelSize: 12
            color: Theme.paper
        }

        Grid {
            id: grid
            columns: 3
            spacing: 22
            focus: true
            Keys.onPressed: event => {
                const k = event.key
                const sendKeys = win.sending
                if (k === Qt.Key_Escape) win.close()
                else if (k === Qt.Key_Return || k === Qt.Key_Enter || (sendKeys && k === Qt.Key_Space)) win.use(win.sel)
                // send mode: the "new empty workspace" bar sits under the grid (sel 0)
                else if (sendKeys && k === Qt.Key_N) win.use(0)
                else if (sendKeys && k === Qt.Key_0) win.use(10)
                else if (sendKeys && win.sel === 0 && k === Qt.Key_Up) win.sel = 8
                else if (sendKeys && win.sel === 0 && k === Qt.Key_Down) win.sel = 2
                else if (sendKeys && win.sel === 0 && (k === Qt.Key_Left || k === Qt.Key_Right)) {}
                else if (sendKeys && win.sel >= 7 && k === Qt.Key_Down) win.sel = 0
                else if (sendKeys && win.sel <= 3 && k === Qt.Key_Up) win.sel = 0
                else if (sendKeys && k === Qt.Key_Tab) win.sel = (win.sel + 1) % 10
                else if (sendKeys && k === Qt.Key_Backtab) win.sel = (win.sel + 9) % 10
                else if (k === Qt.Key_Left)  win.sel = (win.sel + 7) % 9 + 1
                else if (k === Qt.Key_Right) win.sel = win.sel % 9 + 1
                else if (k === Qt.Key_Up)    win.sel = (win.sel + 5) % 9 + 1
                else if (k === Qt.Key_Down)  win.sel = (win.sel + 2) % 9 + 1
                else if (k >= Qt.Key_1 && k <= Qt.Key_9) win.use(k - Qt.Key_0)
                else if (k === Qt.Key_Tab) win.sel = win.sel % 9 + 1
                else return
                event.accepted = true
            }

            Repeater {
                model: 9
                Box {
                    id: cell
                    required property int index
                    readonly property int ws: index + 1
                    readonly property bool current: ws === win.mon.activeWorkspace
                    readonly property var windows: Clients.list.filter(c => c.workspace.id === cell.ws)
                    width: win.cellW; height: win.cellH + 20
                    fill: Theme.paper
                    outlineColor: win.sel === ws || drop_.containsDrag ? Theme.accent : Theme.ink
                    outline: win.sel === ws || drop_.containsDrag ? 3 : Theme.line

                    // Title bar: the number, and how many windows
                    Rectangle {
                        x: cell.outline; y: cell.outline
                        width: parent.width - cell.outline * 2; height: 20 - cell.outline
                        color: cell.current ? Theme.titleFill : Theme.paper
                        Text {
                            x: 6; anchors.verticalCenter: parent.verticalCenter
                            text: cell.ws + (cell.windows.length ? "   " + cell.windows.length + (cell.windows.length === 1 ? " window" : " windows") : "   empty")
                            font.family: Theme.uiFont; font.pixelSize: 11; font.weight: cell.current ? Font.Bold : Font.Normal
                            color: Theme.ink
                        }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Theme.line; color: Theme.ink }
                    }
                    // The workspace as a small desk
                    Rectangle {
                        id: desk
                        x: cell.outline; y: 20
                        width: parent.width - cell.outline * 2; height: win.cellH - cell.outline
                        color: Theme.desk
                        clip: true
                        MouseArea { anchors.fill: parent; onClicked: win.use(cell.ws); hoverEnabled: true; onEntered: win.sel = cell.ws }
                        DropArea { id: drop_; anchors.fill: parent; keys: ["window"]
                                   onDropped: drop => { Clients.moveTo(drop.source.address, cell.ws); Clients.refresh() } }

                        Repeater {
                            model: cell.windows.slice().reverse()    // the most recent on top
                            Item {
                                id: thumb
                                required property var modelData
                                readonly property string address: modelData.address
                                readonly property var handle: Clients.toplevel(modelData.address)
                                x: (modelData.at[0] - win.mon.x) * win.k
                                y: (modelData.at[1] - win.mon.y) * win.k
                                width: Math.max(24, modelData.size[0] * win.k)
                                height: Math.max(18, modelData.size[1] * win.k)
                                Drag.active: dragger.drag.active
                                Drag.keys: ["window"]
                                Drag.source: thumb
                                Drag.hotSpot.x: width / 2; Drag.hotSpot.y: height / 2

                                Rectangle {
                                    anchors.fill: parent
                                    id: face
                                    readonly property bool going: win.sending && thumb.address === win.sendAddr
                                    color: Theme.fill(cell.ws % 5)
                                    border.width: going ? 3 : Theme.line; border.color: going ? Theme.accent : Theme.ink
                                    clip: true
                                    ScreencopyView {
                                        anchors.fill: parent; anchors.margins: face.border.width
                                        captureSource: win.shown ? thumb.handle : null
                                        live: false
                                    }
                                    Image {
                                        anchors.centerIn: parent
                                        width: Math.min(32, parent.width / 2, parent.height / 2); height: width
                                        source: Clients.icon(thumb.modelData.class)
                                        sourceSize: Qt.size(64, 64)
                                    }
                                }
                                MouseArea {
                                    id: dragger
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    drag.target: thumb
                                    drag.threshold: 6
                                    property point home
                                    onPressed: home = Qt.point(thumb.x, thumb.y)
                                    onReleased: {
                                        if (drag.active || thumb.Drag.target) thumb.Drag.drop()
                                        thumb.x = home.x; thumb.y = home.y
                                    }
                                    onClicked: { if (win.sending) { win.use(cell.ws); return } win.close(); Clients.focus(thumb.address) }
                                }
                                // While it is dragged, it flies above the other workspaces
                                states: State {
                                    when: dragger.drag.active
                                    ParentChange { target: thumb; parent: win.contentItem }
                                    PropertyChanges { thumb.z: 10; thumb.opacity: 0.85 }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Send mode: a new, empty workspace (the next free number)
        Box {
            visible: win.sending
            width: grid.width; height: 34
            fill: win.sel === 0 ? Theme.titleFill : Theme.paper
            outlineColor: win.sel === 0 ? Theme.accent : Theme.ink
            outline: win.sel === 0 ? 3 : Theme.line
            Text {
                anchors.centerIn: parent
                text: "+   New empty workspace   (N)"
                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: win.sel === 0 ? Font.Bold : Font.Normal
                color: Theme.ink
            }
            MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: win.sel = 0; onClicked: win.use(0) }
        }
    }
}
