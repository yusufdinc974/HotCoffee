import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// A small pill at the top of the screen that says one thing and leaves:
// the name of the mode you just switched to, and, in cinema mode, an agent
// that needs you (there is no island to tell you).
PanelWindow {
    id: win
    anchors.top: true
    implicitWidth: 520
    implicitHeight: 70
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || pill.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-modetoast"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {}

    property bool shown: false
    property string icon: ""
    property string text: ""
    property color tint: Theme.accent

    function show(icon, text, tint, ms) {
        win.icon = icon; win.text = text; win.tint = tint
        shown = true
        away.interval = ms; away.restart()
    }
    Timer { id: away; onTriggered: win.shown = false }

    Connections {
        target: Modes
        function onEntered() {
            // zen and game promise that nothing is drawn over your window
            if (Modes.mode === "zen" || Modes.mode === "game") { win.shown = false; return }
            const timer = Modes.until > 0 ? "  ·  " + Modes.remainingText : ""
            win.show(Modes.current.icon, Modes.normal ? "Back to normal" : Modes.current.label + " mode" + timer, Theme.accent, 1800)
        }
    }

    readonly property var asking: Agents.attention
    readonly property string askingKey: asking ? asking.key + ":" + asking.since : ""
    onAskingKeyChanged: {
        if (Modes.mode === "cinema" && asking)
            show("", Agents.label(asking.agent) + " · " + asking.project + " needs you", Theme.needs, 6000)
    }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.shown ? 14 : 2
        width: row.implicitWidth + 30; height: 38
        color: Theme.paper
        border.width: Theme.line; border.color: Theme.ink
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 10
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 24; height: 24; border.width: Theme.line; border.color: Theme.ink
                color: win.tint
                Text {
                    anchors.centerIn: parent
                    text: win.icon
                    font.family: Theme.iconFont; font.pixelSize: 12
                    color: Theme.ink
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: win.text
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 420)
                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                color: Theme.text
            }
        }
    }
}
