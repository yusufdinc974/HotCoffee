import QtQuick
import qs.services
import qs.retro

// A push button in the retro look: square, ink outline, a small hard shadow
// that it sinks into when pressed. `primary` fills it with `tint`.
Item {
    id: button
    property string text
    property bool primary: false
    property color tint: Theme.accent
    property real radius: 0              // kept for older callers: the retro look has no rounding
    signal pressed()

    implicitHeight: 26
    implicitWidth: label.implicitWidth + 22
    readonly property bool down: tap.pressed

    Rectangle { x: 2; y: 2; width: button.width; height: button.height; color: Theme.shadow }
    Rectangle {
        x: button.down ? 2 : 0; y: button.down ? 2 : 0
        width: button.width; height: button.height
        color: button.primary ? button.tint : (hover.hovered ? Qt.darker(Theme.paper, 1.06) : Theme.paper)
        border.width: Theme.line; border.color: Theme.ink
        Text {
            id: label
            anchors.centerIn: parent
            text: button.text
            font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
            color: button.primary && Theme.dark ? Theme.paper : Theme.ink
        }
    }
    activeFocusOnTab: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { button.pressed(); event.accepted = true }
    }
    FocusRing {}
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: button.pressed() }
}
