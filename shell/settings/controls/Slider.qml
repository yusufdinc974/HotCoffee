import QtQuick
import qs.services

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

    Item {
        id: track
        width: parent.width - 58; height: parent.height
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 9; width: parent.width - 18; height: 6; radius: 3
            color: Theme.alpha(Theme.text, 0.14)
            Rectangle {
                width: parent.width * slider.ratio; height: parent.height; radius: 3
                color: Theme.accent
            }
        }
        Rectangle {
            width: 18; height: 18; radius: 9
            anchors.verticalCenter: parent.verticalCenter
            x: (track.width - 18) * slider.ratio
            color: Theme.accent
            border.width: 3; border.color: Theme.surface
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
