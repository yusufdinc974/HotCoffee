import QtQuick
import qs.services

// An on/off switch.
Rectangle {
    id: toggle
    property bool on: false
    signal toggled(bool on)

    implicitWidth: 48; implicitHeight: 28
    color: on ? Theme.fill(2) : Theme.paper
    border.width: Theme.line; border.color: Theme.ink
    opacity: enabled ? 1 : 0.45
    Behavior on color { ColorAnimation { duration: 160 } }

    Rectangle {
        width: 18; height: 18
        y: 5
        x: toggle.on ? toggle.width - width - 5 : 5
        color: toggle.on ? Theme.ink : Theme.paper
        border.width: Theme.line; border.color: Theme.ink
        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: toggle.toggled(!toggle.on) }
}
