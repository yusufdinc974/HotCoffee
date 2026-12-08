import QtQuick
import qs.services

// An on/off switch.
Rectangle {
    id: toggle
    property bool on: false
    signal toggled(bool on)

    implicitWidth: 48; implicitHeight: 28; radius: 14
    color: on ? Theme.accent : Theme.alpha(Theme.text, 0.2)
    opacity: enabled ? 1 : 0.45
    Behavior on color { ColorAnimation { duration: 160 } }

    Rectangle {
        width: 20; height: 20; radius: 10
        y: 4
        x: toggle.on ? toggle.width - width - 4 : 4
        color: toggle.on ? Theme.bg : Theme.surface
        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: toggle.toggled(!toggle.on) }
}
