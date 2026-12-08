import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services

// The Agents deck as a pop-up over whatever you are doing (Super + Shift + A).
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || card.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-agents"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property bool shown: false
    function show(key) { if (key) deck.open(key); shown = true }

    IpcHandler {
        target: "agents"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
        function story(key: string): void { win.show(key) }
        function today(): void { deck.panel = "history"; win.shown = true }
        function panel(name: string): void { deck.panel = name; win.shown = true }   // toolkit | usage | history
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.72)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        TapHandler { onTapped: win.shown = false }
    }

    Item {
        id: card
        anchors.fill: parent
        anchors.margins: 60
        anchors.topMargin: 70
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.97
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        focus: true
        Keys.onEscapePressed: deck.openKey !== "" ? deck.openKey = "" : win.shown = false
        Deck { id: deck; anchors.fill: parent }
    }
}
