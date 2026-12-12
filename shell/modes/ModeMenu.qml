import QtQuick
import qs.retro
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.power

// The mode menu (Super + M): six big tiles, like the power menu.
// Arrows or 1-6 pick a mode, Enter switches to it.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || tiles.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-modes"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    property bool shown: false
    property int index: 0
    readonly property var tints: [Theme.accent, Theme.working, Theme.done, Theme.needs,
                                  Theme.mix(Theme.accent, Theme.needs, 0.5), Theme.mix(Theme.done, Theme.accent, 0.5)]

    onShownChanged: if (shown) index = Math.max(0, Modes.list.findIndex(m => m.id === Modes.mode))
    function move(by) { index = (index + by + Modes.list.length) % Modes.list.length }
    function activate() { shown = false; Modes.set(Modes.list[index].id) }

    IpcHandler {
        target: "modes"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
        function select(name: string): void {
            const at = Modes.list.findIndex(m => m.id === name)
            if (at >= 0) win.index = at
        }
        function activate(): void { if (win.shown) win.activate() }
        function status(): string {
            return Modes.mode + (Modes.until > 0 ? ", " + Modes.remaining + " s left" : "")
                + ", bar " + (Modes.barShown ? "shown" : "hidden")
                + ", notifications " + (Modes.holdsNotifs ? "held" : "free")
                + ", alerts " + (Modes.holdsAlerts ? "queued" : "shown")
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.bg, 0.72)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        // only a click outside the tiles closes (taps on it reach this handler too)
        TapHandler { onTapped: point => { if (!tiles.contains(tiles.mapFromItem(parent, point.position.x, point.position.y))) win.shown = false } }
    }

    Column {
        id: tiles
        anchors.centerIn: parent
        spacing: 26
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.94
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }

        focus: true
        Keys.onEscapePressed: win.shown = false
        Keys.onLeftPressed: win.move(-1)
        Keys.onUpPressed: win.move(-1)
        Keys.onRightPressed: win.move(1)
        Keys.onDownPressed: win.move(1)
        Keys.onTabPressed: win.move(1)
        Keys.onBacktabPressed: win.move(-1)
        Keys.onReturnPressed: win.activate()
        Keys.onEnterPressed: win.activate()
        Keys.onSpacePressed: win.activate()
        Keys.onPressed: event => {
            const n = event.key - Qt.Key_1
            if (n >= 0 && n < Modes.list.length) { win.index = n; win.activate(); event.accepted = true }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 20
            Repeater {
                model: Modes.list
                Tile {
                    id: tile
                    required property var modelData
                    required property int index
                    label: modelData.label
                    icon: modelData.icon
                    tint: win.tints[index]
                    selected: win.index === index
                    onEntered: win.index = index
                    onPressed: { win.index = index; win.activate() }

                    // The mode you are in wears a small "on" tag
                    Rectangle {
                        visible: Modes.mode === tile.modelData.id
                        anchors { top: parent.top; right: parent.right; margins: 12 }
                        width: on.implicitWidth + 16; height: 20; border.width: Theme.line; border.color: Theme.ink
                        color: tile.tint
                        Text {
                            id: on
                            anchors.centerIn: parent
                            text: "on"
                            font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.Bold
                            color: Theme.ink
                        }
                    }
                    // ...and every tile shows its number key
                    Text {
                        anchors { top: parent.top; left: parent.left; margins: 14 }
                        text: tile.index + 1
                        font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                        color: Theme.muted
                    }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Modes.list[win.index].hint
            color: Theme.text
            font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Arrows or 1 to 6  ·  Enter to switch  ·  Esc to close"
            color: Theme.muted
            font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Medium
        }
    }
}
