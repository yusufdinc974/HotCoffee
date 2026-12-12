import QtQuick
import qs.services
import qs.retro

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
    activeFocusOnTab: true
    Keys.onPressed: event => {
        const k = event.key
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) toggle.toggled(!toggle.on)
        else if (k === Qt.Key_Left && toggle.on) toggle.toggled(false)
        else if (k === Qt.Key_Right && !toggle.on) toggle.toggled(true)
        else return
        event.accepted = true
    }
    FocusRing {}
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: toggle.toggled(!toggle.on) }
}
