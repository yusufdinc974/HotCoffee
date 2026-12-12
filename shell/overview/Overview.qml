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
    property int sel: 1                       // the workspace the keys point at
    readonly property var mon: Clients.monitors.find(m => m.name === screen?.name) ?? { x: 0, y: 0, width: 1920, height: 1080, activeWorkspace: 1 }

    function open() {
        const name = Hyprland.focusedMonitor?.name
        screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0]
        Clients.refresh()
        sel = Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1
        shown = true
        grid.forceActiveFocus()
    }
    function close() { shown = false }
    function go(ws) { close(); Clients.goTo(ws) }

    IpcHandler {
        target: "overview"
        function toggle(): void { win.shown ? win.close() : win.open() }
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

    readonly property real cellW: Math.min((width - 160) / 3, (height - 200) / 3 * mon.width / mon.height)
    readonly property real cellH: cellW * mon.height / mon.width
    readonly property real k: cellW / mon.width          // screen pixels to overview pixels

    Column {
        anchors.centerIn: parent
        spacing: 14

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Overview   ·   click a window to go to it, drag it to move it, Esc to close"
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
                if (k === Qt.Key_Escape) win.close()
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.go(win.sel)
                else if (k === Qt.Key_Left)  win.sel = (win.sel + 7) % 9 + 1
                else if (k === Qt.Key_Right) win.sel = win.sel % 9 + 1
                else if (k === Qt.Key_Up)    win.sel = (win.sel + 5) % 9 + 1
                else if (k === Qt.Key_Down)  win.sel = (win.sel + 2) % 9 + 1
                else if (k >= Qt.Key_1 && k <= Qt.Key_9) win.go(k - Qt.Key_0)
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
                        MouseArea { anchors.fill: parent; onClicked: win.go(cell.ws); hoverEnabled: true; onEntered: win.sel = cell.ws }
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
                                    color: Theme.fill(cell.ws % 5)
                                    border.width: Theme.line; border.color: Theme.ink
                                    clip: true
                                    ScreencopyView {
                                        anchors.fill: parent; anchors.margins: Theme.line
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
                                    onClicked: { win.close(); Clients.focus(thumb.address) }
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
    }
}
