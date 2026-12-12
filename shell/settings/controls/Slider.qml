import QtQuick
import qs.services
import qs.retro

// A slider with its value written next to it.
Item {
    id: slider
    property real from: 0
    property real to: 100
    property real step: 1
    property real value: 0
    property string suffix: " px"
    signal moved(real value)

    // While dragging, the knob follows the hand, not the file.
    property real held: value
    readonly property real shown: area.pressed ? held : value
    readonly property real ratio: Math.max(0, Math.min(1, (shown - from) / (to - from)))

    implicitWidth: 268; implicitHeight: 28

    // Keys: Left / Right (or - / +) one step, PgDn / PgUp ten steps, Home / End the ends.
    activeFocusOnTab: true
    function nudge(to) {
        const v = Math.max(from, Math.min(slider.to, Math.round(to / step) * step))
        if (v !== value) moved(v)
    }
    Keys.onPressed: event => {
        const k = event.key
        // Up / Down belong to the page (next row); Left at the lowest goes back to the list
        if ((k === Qt.Key_Left || k === Qt.Key_Minus) && value > from) nudge(value - step)
        else if (k === Qt.Key_Right || k === Qt.Key_Plus || k === Qt.Key_Equal) nudge(value + step)
        else if (k === Qt.Key_PageDown) nudge(value - step * 10)
        else if (k === Qt.Key_PageUp) nudge(value + step * 10)
        else if (k === Qt.Key_Home) nudge(from)
        else if (k === Qt.Key_End) nudge(to)
        else return
        event.accepted = true
    }
    FocusRing {}

    Item {
        id: track
        width: parent.width - 58; height: parent.height
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 9; width: parent.width - 18; height: 6
            color: Theme.paper
            Rectangle {
                width: parent.width * slider.ratio; height: parent.height
                color: Theme.ink
            }
        }
        Rectangle {
            width: 18; height: 18
            anchors.verticalCenter: parent.verticalCenter
            x: (track.width - 18) * slider.ratio
            color: Theme.paper
            border.width: Theme.line; border.color: Theme.ink
            scale: area.pressed ? 1.2 : (area.containsMouse ? 1.1 : 1)
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            function pick(mouseX) {
                const raw = slider.from + (slider.to - slider.from) * Math.max(0, Math.min(1, (mouseX - 9) / (width - 18)))
                const value = Math.round(raw / slider.step) * slider.step
                if (value === slider.held && value === slider.value) return
                slider.held = value
                slider.moved(value)
            }
            onPressed: mouse => { slider.held = slider.value; pick(mouse.x) }
            onPositionChanged: mouse => { if (pressed) pick(mouse.x) }
        }
    }
    Text {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: slider.shown + slider.suffix
        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
        color: Theme.text
    }
}
