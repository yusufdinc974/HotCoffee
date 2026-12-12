import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.retro

// Alt + Tab: the open windows, most recently used first, as a row of little
// screens. Keep Alt down and press Tab to move on (Shift + Tab goes back);
// let go of Alt and that window comes forward. Esc puts everything back.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown
    WlrLayershell.namespace: Theme.riceId + "-switcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    property bool shown: false
    property int sel: 0
    property int pendingStep: 0      // a Tab pressed before the list arrived
    readonly property var items: Clients.list.slice(0, 12)

    function step(by) {
        if (!shown) {
            const name = Hyprland.focusedMonitor?.name
            screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0]
            sel = 0
            pendingStep = by
            Clients.refresh()
            shown = true
            row.forceActiveFocus()
            return
        }
        if (items.length > 0) sel = (sel + by + items.length) % items.length
    }
    function done() {
        if (!shown) return
        shown = false
        const item = items[sel]
        if (item) Clients.focus(item.address)
    }
    function cancel() { shown = false }

    Connections {
        target: Clients
        enabled: win.shown
        function onRefreshed() {
            if (win.pendingStep !== 0 && win.items.length > 0) {
                win.sel = (win.pendingStep + win.items.length) % win.items.length
                win.pendingStep = 0
            }
        }
    }

    IpcHandler {
        target: "switcher"
        function next(): void   { win.step(1) }
        function prev(): void   { win.step(-1) }
        function done(): void   { win.done() }
        function cancel(): void { win.cancel() }
    }

    MouseArea { anchors.fill: parent; onClicked: win.cancel() }

    Box {
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, row.implicitWidth + 32)
        height: row.implicitHeight + 32 + 30
        fill: Theme.paper

        Text {
            x: 16; y: 10
            width: parent.width - 32
            text: win.items[win.sel] ? win.items[win.sel].title : "No windows open"
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
            color: Theme.ink
        }

        Row {
            id: row
            x: 16; y: 38
            spacing: 12
            focus: true
            Keys.onPressed: event => {
                const k = event.key
                if (k === Qt.Key_Escape) win.cancel()
                else if (k === Qt.Key_Tab || k === Qt.Key_Right) win.step(1)
                else if (k === Qt.Key_Backtab || k === Qt.Key_Left) win.step(-1)
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.done()
                else return
                event.accepted = true
            }
            Keys.onReleased: event => {
                if (event.key === Qt.Key_Alt || event.key === Qt.Key_Meta || event.key === Qt.Key_Super_L) {
                    win.done()
                    event.accepted = true
                }
            }

            Repeater {
                model: win.items
                Column {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property bool on: index === win.sel
                    spacing: 6
                    Box {
                        width: 168; height: 108
                        fill: card.on ? Theme.accent : Theme.fill(card.index % 5)
                        outline: card.on ? 3 : Theme.line
                        drop: card.on ? Theme.drop : 2
                        ScreencopyView {
                            anchors.fill: parent; anchors.margins: 6
                            captureSource: win.shown ? Clients.toplevel(card.modelData.address) : null
                            live: false
                        }
                        Image {
                            anchors { right: parent.right; bottom: parent.bottom; margins: -6 }
                            width: 32; height: 32
                            source: Clients.icon(card.modelData.class)
                            sourceSize: Qt.size(64, 64)
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            onEntered: win.sel = card.index
                            onClicked: { win.sel = card.index; win.done() }
                        }
                    }
                    Text {
                        width: 168
                        text: (card.modelData.class || "window") + "  ·  " + card.modelData.workspace.id
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        font.family: Theme.uiFont; font.pixelSize: 11
                        color: card.on ? Theme.ink : Theme.muted
                    }
                }
            }
        }
    }
}
