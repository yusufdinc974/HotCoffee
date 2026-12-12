import QtQuick
import qs.services

// An agent drawn as a small old computer monitor. The case wears the agent's
// own colour; the screen says what it is doing: a blinking cursor while it
// works, "?" when it needs you, "ok" when done, "!" when it stopped, "zz" idle.
// `size` scales it: 1 for a main agent, about 0.45 for its threads and helpers.
Item {
    id: mon
    property color tint: Theme.accent
    property string state_: "idle"
    property real size: 1
    property string label: ""            // optional word under the stand
    readonly property int caseW: Math.round(64 * size)
    readonly property int caseH: Math.round(48 * size)
    readonly property int bezel: Math.max(2, Math.round(5 * size))

    implicitWidth: Math.max(caseW + 2, word.visible ? word.implicitWidth : 0)
    implicitHeight: caseH + standH + baseH + (word.visible ? word.implicitHeight + 3 : 0) + 2
    readonly property int standH: Math.max(3, Math.round(5 * size))
    readonly property int baseH: Math.max(3, Math.round(5 * size))

    readonly property string glyph: state_ === "needs" ? "?" : state_ === "done" ? "ok"
                                  : state_ === "error" || state_ === "lost" ? "!" : state_ === "idle" ? "zz" : ""
    property bool blink: true
    Timer {
        running: mon.visible && (mon.state_ === "working" || mon.state_ === "needs")
        interval: mon.state_ === "needs" ? 450 : 600; repeat: true
        onTriggered: mon.blink = !mon.blink
        onRunningChanged: mon.blink = true
    }

    Item {
        id: body
        anchors.horizontalCenter: parent.horizontalCenter
        width: mon.caseW + 2; height: mon.caseH + mon.standH + mon.baseH + 2

        // hard shadow of the case
        Rectangle { x: 2; y: 2; width: mon.caseW; height: mon.caseH; color: Theme.shadow }
        Rectangle {
            id: box
            width: mon.caseW; height: mon.caseH
            color: mon.tint
            border.width: Theme.line; border.color: Theme.ink
            Rectangle {
                id: glass
                anchors.fill: parent; anchors.margins: mon.bezel
                color: Theme.screen
                border.width: Theme.line; border.color: Theme.ink
                clip: true
                Text {
                    anchors.centerIn: parent
                    visible: mon.glyph !== ""
                    text: mon.glyph
                    font.family: Theme.monoFont; font.weight: Font.Bold
                    font.pixelSize: Math.max(7, Math.round(16 * mon.size))
                    color: mon.state_ === "needs" ? (mon.blink ? Theme.needs : mon.tint) : mon.state_ === "error" || mon.state_ === "lost" ? Theme.needs : mon.tint
                }
                // working: a line of text being typed, and a cursor
                Row {
                    visible: mon.state_ === "working"
                    anchors.centerIn: parent
                    spacing: Math.max(1, Math.round(2 * mon.size))
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            width: Math.max(2, Math.round(5 * mon.size)); height: width
                            color: mon.tint
                            opacity: (Math.floor(Date.now() / 600) + index) % 3 === 0 || mon.blink ? 1 : 0.35
                        }
                    }
                    Rectangle { width: Math.max(2, Math.round(5 * mon.size)); height: Math.max(3, Math.round(9 * mon.size)); color: mon.tint; visible: mon.blink }
                }
            }
        }
        // the stand and the base
        Rectangle {
            anchors.horizontalCenter: box.horizontalCenter
            y: mon.caseH - Theme.line
            width: Math.round(mon.caseW * 0.24); height: mon.standH + Theme.line
            color: mon.tint; border.width: Theme.line; border.color: Theme.ink
        }
        Rectangle {
            anchors.horizontalCenter: box.horizontalCenter
            y: mon.caseH + mon.standH - Theme.line
            width: Math.round(mon.caseW * 0.56); height: mon.baseH
            color: mon.tint; border.width: Theme.line; border.color: Theme.ink
        }
    }
    Text {
        id: word
        visible: mon.label !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: body.height + 3
        text: mon.label
        width: Math.min(implicitWidth, Math.max(mon.caseW + 24, 60))
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        font.family: Theme.uiFont; font.pixelSize: 11
        color: Theme.ink
    }
}
