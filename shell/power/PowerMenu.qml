import QtQuick
import qs.retro
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services

// The power menu (Super + Shift + E): five big tiles in the middle of the screen.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || tiles.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-power"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    signal lock()

    property bool shown: false
    property int index: 0
    property int armed: -1          // the tile waiting for its second press
    // A dry run only logs the command: for trying the menu without losing work.
    property bool dryRun: Quickshell.env("HOTCOFFEE_DRY_RUN") === "1"
    property string last: ""        // the last command, run or only logged

    readonly property var items: [
        { id: "lock",     label: "Lock",      icon: "", tint: Theme.accent,  confirm: false, command: [] },
        { id: "logout",   label: "Log out",   icon: "", tint: Theme.working, confirm: true,
          command: ["sh", "-c", "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"] },
        { id: "suspend",  label: "Suspend",   icon: "", tint: Theme.done,    confirm: false, command: ["systemctl", "suspend"] },
        { id: "restart",  label: "Restart",   icon: "", tint: Theme.mix(Theme.accent, Theme.needs, 0.5), confirm: true, command: ["systemctl", "reboot"] },
        { id: "shutdown", label: "Shut down", icon: "", tint: Theme.needs,   confirm: true,  command: ["systemctl", "poweroff"] }
    ]

    onShownChanged: if (shown) { index = 0; armed = -1 }
    function move(by) { index = (index + by + items.length) % items.length; armed = -1 }
    function select(name) {
        const at = items.findIndex(item => item.id === name)
        if (at >= 0) { index = at; armed = -1 }
    }
    function activate() {
        const item = items[index]
        if (item.confirm && armed !== index) { armed = index; disarm.restart(); return }
        shown = false
        if (item.id === "lock") { last = "lock"; win.lock(); return }
        last = item.command.join(" ")
        if (dryRun) { console.log("power menu, dry run:", last); return }
        if (item.id === "suspend" && Settings.lockOnSuspend) win.lock()
        Quickshell.execDetached(item.command)
    }
    // A forgotten "press again" should not stay loaded.
    Timer { id: disarm; interval: 5000; onTriggered: win.armed = -1 }

    IpcHandler {
        target: "power"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
        function select(name: string): void { win.select(name) }
        function activate(): void { if (win.shown) win.activate() }
        function dryRun(on: bool): void { win.dryRun = on }
        function last(): string { return win.last }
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

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 20
            Repeater {
                model: win.items
                Tile {
                    required property var modelData
                    required property int index
                    label: modelData.label
                    icon: modelData.icon
                    tint: modelData.tint
                    selected: win.index === index
                    armed: win.armed === index
                    onEntered: win.index = index
                    onPressed: { win.index = index; win.activate() }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: win.armed >= 0 ? "Press again to confirm"
                                 : "Arrows to move  ·  Enter to choose  ·  Esc to close"
            color: win.armed >= 0 ? Theme.text : Theme.muted
            font.family: Theme.uiFont; font.pixelSize: 14
            font.weight: win.armed >= 0 ? Font.DemiBold : Font.Medium
        }
    }
}
