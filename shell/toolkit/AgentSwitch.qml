import QtQuick
import qs.services
import qs.retro

// "Claude [on]" / "Codex [off]": one agent's switch for one item. It is dimmed
// when that agent has no such thing, or has no way to switch it.
Item {
    id: sw
    property string label: "Claude"
    property var side: ({ has: false, on: false, can: false, why: "" })
    signal flipped(bool on)

    readonly property bool usable: side.has && side.can
    implicitWidth: 112; implicitHeight: 30
    opacity: usable ? 1 : (side.has ? 0.55 : 0.3)

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: sw.label
        font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
        color: sw.side.has && sw.side.on ? Theme.text : Theme.muted
    }
    Rectangle {
        id: track
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 46; height: 26; radius: 0
        color: sw.side.has && sw.side.on ? Theme.accent : Theme.alpha(Theme.text, 0.2)
        Behavior on color { ColorAnimation { duration: 160 } }
        Rectangle {
            width: 18; height: 18; radius: 0; y: 4
            x: sw.side.has && sw.side.on ? track.width - width - 4 : 4
            color: sw.side.has && sw.side.on ? Theme.bg : Theme.surface
            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
            Text {   // a small lock: shown as it is, but not switchable from here
                anchors.centerIn: parent
                visible: sw.side.has && !sw.side.can
                text: ""
                font.family: Theme.iconFont; font.pixelSize: 9
                color: Theme.muted
            }
        }
    }
    HoverHandler { cursorShape: sw.usable ? Qt.PointingHandCursor : Qt.ArrowCursor }
    activeFocusOnTab: true
    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { if (sw.usable) sw.flipped(!sw.side.on); event.accepted = true } }
    FocusRing {}
    TapHandler { enabled: sw.usable; onTapped: sw.flipped(!sw.side.on) }
}
